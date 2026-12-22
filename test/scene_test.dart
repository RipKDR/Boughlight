import 'dart:async';
import 'dart:convert';

import 'package:boughlight/scene.dart';
import 'package:boughlight/storage.dart';
import 'package:boughlight/storage_native.dart' as native;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('catalog and 100 remixes round trip; every style has a look', () {
    expect(presets.map((e) => e.tree).toSet(), Tree.values.toSet());
    for (final s in [...presets, ...List.generate(100, remix)]) {
      expect(Scene.decode(s.encode()).encode(), s.encode());
      expect(s.charms.length, lessThan(maxCharms));
    }
    expect(remix(2).encode(), remix(2).encode());
  });
  test('captions share validation between the maker and scene decoding', () {
    for (final bad in ['A\tB', 'A\nB', '\x00', 'A\x1fB']) {
      expect(isValidText(bad, 24), isFalse);
    }
    expect(isValidText('Harry', 24), isTrue);
    final data = jsonDecode(presets.first.encode()) as Map<String, dynamic>;
    final charms = (data['charms'] as List).cast<Map<String, dynamic>>();
    charms[0]['text'] = 'A\tB';
    expect(() => Scene.decode(jsonEncode(data)), throwsFormatException);
  });
  test(
    'cross-tab save conflicts keep newer data and retry after resolution',
    () async {
      bool conflict = true;
      final writes = <String>[];
      final e = Editor(
        presets.first,
        save: (value, {required rotate}) async {
          if (conflict) throw const native.StudioConflict();
          writes.add(value);
        },
      );
      e.apply(presets[1]);
      await e.flush();
      expect(e.saveFailed, isTrue);
      expect(e.saveMessage, contains('another tab'));
      expect(writes, isEmpty);
      conflict = false;
      await e.flush();
      expect(e.saveFailed, isFalse);
      expect(writes, hasLength(1));
    },
  );
  test('rejects malformed and out-of-range scenes', () {
    final m = jsonDecode(presets.first.encode()) as Map<String, dynamic>;
    for (final data in [
      '{',
      '[]',
      jsonEncode({...m, 'tree': 'risky'}),
      jsonEncode({...m, 'v': 7}),
      jsonEncode({...m, 'speed': -1}),
      jsonEncode({
        ...m,
        'pictures': ['AAAA'],
      }),
      jsonEncode({...m, 'charms': List.filled(maxCharms + 1, {})}),
    ]) {
      expect(() => Scene.decode(data), throwsFormatException);
    }
  });
  test(
    'one undo per drag; new edits invalidate redo; cancel restores',
    () async {
      final writes = <String>[];
      final e = Editor(
        presets.first,
        save: (data, {required rotate}) async {
          writes.add(data);
        },
      );
      for (int i = 0; i < 80; i++) {
        e.preview(e.scene.copy(glow: i / 100));
      }
      e.end();
      e.undo();
      expect(e.scene, same(presets.first));
      expect(e.canUndo, isFalse);
      e.redo();
      expect(e.scene.glow, .79);
      e.undo();
      e.apply(presets.last);
      expect(e.canRedo, isFalse);
      e.preview(presets[3]);
      e.cancel();
      expect(e.scene, same(presets.last));
      e.keep(' My night ');
      await e.flush();
      final opened = await Editor.open(read: (backup) async => writes.last);
      expect(opened.saved.single.name, 'My night');
      expect(opened.scene.tree, Tree.crystal);
    },
  );
  test('slow storage never races writes or loses newest state', () async {
    final first = Completer<void>();
    final writes = <String>[];
    final e = Editor(
      presets.first,
      save: (data, {required rotate}) async {
        writes.add(data);
        if (writes.length == 1) await first.future;
      },
    );
    for (final s in presets) {
      e.apply(s);
    }
    expect(writes.length, 1);
    first.complete();
    await e.flush();
    expect(writes.length, 2);
    expect(
      Scene.decode(jsonDecode(writes.last)['working']).name,
      presets.last.name,
    );
  });
  test(
    'fallback survives corrupt primary and write failures can retry',
    () async {
      final backup = jsonEncode({
        'schema': 1,
        'working': presets[2].encode(),
        'saved': [],
      });
      bool fail = true;
      final e = await Editor.open(
        read: (old) async => old ? backup : 'broken',
        save: (data, {required rotate}) async {
          expect(rotate, isFalse);
          if (fail) throw StateError('Full disk');
        },
      );
      expect(e.scene.name, presets[2].name);
      expect(e.notice, isNotNull);
      e.apply(presets[1]);
      await e.flush();
      expect(e.saveFailed, isTrue);
      fail = false;
      await e.flush();
      expect(e.saveFailed, isFalse);
    },
  );
  test('light drawing rejects bad geometry and a point flood', () {
    final data = jsonDecode(presets.first.encode()) as Map<String, dynamic>;
    for (final strokes in [
      [
        [
          [900, 3],
        ],
      ],
      [
        [
          [100, 1001],
        ],
      ],
      [
        List.filled(maxLightDots + 1, [13, 17]),
      ],
      [[]],
    ]) {
      expect(
        () => Scene.decode(jsonEncode({...data, 'trails': strokes})),
        throwsFormatException,
      );
    }
  });
  test('new ornament placement is bounded and avoids occupied positions', () {
    var s = presets.first;
    while (s.charms.length < maxCharms) {
      final p = s.nextSpot();
      expect(s.charms.any((c) => p.dx == c.x && p.dy == c.y), isFalse);
      s = s.add(Charm(Kind.cat, p.dx, p.dy, swatches.first));
    }
    expect(() => s.add(s.charms.first), throwsFormatException);
    expect(Scene.decode(s.encode()).charms.length, maxCharms);
  });
}

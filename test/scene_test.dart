import 'dart:async';
import 'dart:convert';

import 'package:boughlight/moods.dart';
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
  test('scenes from before patterns existed keep their look', () {
    final data = jsonDecode(presets.first.encode()) as Map<String, dynamic>;
    for (final c in (data['charms'] as List).cast<Map<String, dynamic>>()) {
      c
        ..remove('pattern')
        ..remove('accent');
    }
    final old = Scene.decode(jsonEncode(data));
    expect(old.charms.map((c) => c.pattern).toSet(), {Pattern.plain});
    expect(old.charms.map((c) => c.accent).toSet(), {cream});
    // A plain ornament writes no new keys, so older hosts see what they expect.
    final plain = presets.first.copy(
      charms: [const Charm(Kind.globe, .5, .5, 0xffd63c43)],
    );
    expect(plain.encode(), isNot(contains('"pattern"')));
    expect(plain.encode(), isNot(contains('"accent"')));
    final charm = (data['charms'] as List).first as Map<String, dynamic>;
    for (final bad in [
      {...charm, 'pattern': 'paisley'},
      {...charm, 'accent': 'red'},
    ]) {
      expect(
        () => Scene.decode(
          jsonEncode({
            ...data,
            'charms': [bad],
          }),
        ),
        throwsFormatException,
      );
    }
  });
  test('ornaments follow onto every centrepiece and stay in range', () {
    for (final from in presets) {
      for (final to in Tree.values) {
        final s = from.onTree(to);
        expect(s.tree, to);
        expect(s.charms.length, from.charms.length);
        for (final c in s.charms) {
          expect(c.x, inInclusiveRange(0, 1));
          expect(c.y, inInclusiveRange(0, 1));
        }
        expect(Scene.decode(s.encode()).encode(), s.encode());
      }
    }
  });
  test('moods and shuffles stay valid and leave the rest alone', () {
    for (final m in moods) {
      final looks = <String>{};
      for (int seed = 0; seed < 25; seed++) {
        final s = m.roll(seed);
        expect(Scene.decode(s.encode()).encode(), s.encode());
        looks.add('${s.tree}${s.sky}${s.lights}');
      }
      expect(looks.length, greaterThan(2), reason: m.name);
    }
    final s = presets[3];
    for (int seed = 0; seed < 25; seed++) {
      expect(shuffleTree(s, seed).sky, s.sky);
      expect(shuffleTrim(s, seed).tree, s.tree);
      expect(shuffleLight(s, seed).charms, s.charms);
      expect(shuffleWorld(s, seed).tree, s.tree);
    }
  });
  test('a new start sets the last design aside; damage never blocks', () async {
    final writes = <String>[];
    final e = Editor(
      presets.first,
      save: (data, {required rotate}) async => writes.add(data),
    );
    for (int i = 0; i < recentLimit + 3; i++) {
      e.apply(e.scene.copy(name: 'Night $i'));
      e.start(presets[1]);
    }
    expect(e.recent.length, recentLimit);
    expect(e.recent.first.name, 'Night ${recentLimit + 2}');
    await e.flush();
    final data = jsonDecode(writes.last) as Map<String, dynamic>;
    var again = await Editor.open(read: (_) async => writes.last);
    expect(again.recent.map((s) => s.name), e.recent.map((s) => s.name));
    data['recent'] = ['broken', ...data['recent'] as List];
    again = await Editor.open(read: (_) async => jsonEncode(data));
    expect(again.scene.name, presets[1].name);
    expect(again.recent, isNotEmpty);
    // Storage written before recents existed.
    data.remove('recent');
    again = await Editor.open(read: (_) async => jsonEncode(data));
    expect(again.recent, isEmpty);
    expect(again.scene.name, presets[1].name);
  });
}

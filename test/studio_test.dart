import 'dart:convert';

import 'package:boughlight/export.dart' show FrameSize;
import 'package:boughlight/main.dart';
import 'package:boughlight/moods.dart';
import 'package:boughlight/pictures.dart';
import 'package:boughlight/platform.dart';
import 'package:boughlight/scene.dart';
import 'package:boughlight/stage.dart';
import 'package:boughlight/storage.dart';
import 'package:boughlight/trees.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Editor> mount(
  WidgetTester t,
  Size size, {
  double scale = 1,
  Scene? starting,
  bool enter = true,
  bool fresh = false,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  t.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(() {
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
    t.platformDispatcher.clearTextScaleFactorTestValue();
    t.platformDispatcher.clearAccessibilityFeaturesTestValue();
  });
  final editor = Editor(
    starting ?? presets.first,
    save: (v, {required rotate}) async {},
  )..fresh = fresh;
  await t.pumpWidget(Boughlight(editor));
  await t.pumpAndSettle();
  if (enter) await click(t, find.text('Keep decorating'));
  return editor;
}

Future<void> click(WidgetTester t, Finder target) async {
  await t.ensureVisible(target.first);
  await t.pumpAndSettle();
  await t.tap(target.first);
  await t.pumpAndSettle();
}

void main() {
  for (final dims in [
    const Size(320, 568),
    const Size(360, 640),
    const Size(375, 812),
    const Size(844, 390),
    const Size(768, 1024),
    const Size(1366, 768),
  ]) {
    testWidgets('All pages fit ${dims.width} × ${dims.height}', (t) async {
      await mount(t, dims, enter: false);
      await t.ensureVisible(find.text('Paste a scene code'));
      await t.pumpAndSettle();
      await click(t, find.text('Keep decorating'));
      // Reduced motion already holds the scene still, so nothing to pause.
      expect(find.byTooltip('Pause preview'), findsNothing);
      for (final tab in ['Shape', 'Trim', 'Light', 'World']) {
        await click(t, find.text(tab));
        if (find.text('Show all').evaluate().isNotEmpty) {
          await click(t, find.text('Show all'));
          await click(t, find.text('Show less'));
        }
      }
      expect(
        find.byTooltip('Use wallpaper').evaluate().isNotEmpty ||
            find.text('Use wallpaper').evaluate().isNotEmpty,
        isTrue,
      );
      await click(t, find.text('Finish'));
      expect(find.textContaining('Save PNG'), findsOneWidget);
      for (final frame in FrameSize.values) {
        await click(t, find.text(frame.label));
        expect(find.text('Save PNG · ${frame.w} × ${frame.h}'), findsOneWidget);
      }
      await click(t, find.text('Back'));
      await click(t, find.byTooltip('Home'));
      expect(find.text('Keep decorating'), findsOneWidget);
    });
  }
  testWidgets('accessibility scale and keyboard-sized phone remain usable', (
    t,
  ) async {
    await mount(t, const Size(375, 667), scale: 2);
    for (final tab in ['World', 'Shape', 'Light', 'Trim']) {
      await click(t, find.text(tab));
    }
    await click(t, find.text('Make a keepsake'));
    await click(t, find.byTooltip('Close maker'));
    await click(t, find.text('Finish'));
    await t.ensureVisible(find.text('Copy code'));
  });
  testWidgets('first visit explains itself, then steps aside', (t) async {
    final e = await mount(t, const Size(390, 844), enter: false, fresh: true);
    expect(find.text('Keep decorating'), findsNothing);
    await click(t, find.text('Start decorating'));
    expect(find.textContaining('Select an ornament'), findsOneWidget);
    await click(t, find.byTooltip('Dismiss tip'));
    expect(find.textContaining('Select an ornament'), findsNothing);
    await click(t, find.text('Sugar house'));
    expect(e.fresh, isFalse);
    await click(t, find.byTooltip('Home'));
    expect(find.text('Keep decorating'), findsOneWidget);
  });
  testWidgets('a mood is only an offer until it is chosen', (t) async {
    final e = await mount(t, const Size(1366, 768), enter: false);
    e.apply(e.scene.copy(name: 'My own'));
    await t.pumpAndSettle();
    await click(t, find.text('Sugar rush'));
    expect(e.scene.name, 'My own');
    expect(find.text('Make it mine'), findsOneWidget);
    await click(t, find.text('Another'));
    await click(t, find.text('Back to My own'));
    expect(find.text('Keep decorating'), findsOneWidget);
    await click(t, find.text('Sugar rush'));
    await click(t, find.text('Make it mine'));
    expect(e.scene.encode(), presets[moods[1].cover].encode());
    expect(e.recent.single.name, 'My own');
    await click(t, find.byTooltip('Home'));
    expect(find.text('Set aside'), findsOneWidget);
    await click(t, find.text('My own'));
    expect(e.scene.name, 'My own');
  });
  testWidgets('surprise is one undo away from the design it replaced', (
    t,
  ) async {
    final e = await mount(t, const Size(1366, 768));
    final before = e.scene;
    await click(t, find.text('Surprise me'));
    expect(e.scene.encode(), isNot(before.encode()));
    await click(t, find.byTooltip('Undo'));
    expect(e.scene.encode(), before.encode());
    await click(t, find.byTooltip('Shuffle shape only'));
    expect(e.scene.sky, before.sky);
    expect(e.scene.charms.length, before.charms.length);
  });
  testWidgets('oddity, keyboard, duplicate, delete, drag, undo and redo', (
    t,
  ) async {
    final e = await mount(t, const Size(1280, 810));
    await click(t, find.text('Cactus'));
    expect(e.scene.tree, Tree.cactus);
    await click(t, find.text('Trim'));
    await click(t, find.text('Oddities'));
    await click(t, find.text('Pizza'));
    expect(e.scene.charms.last.kind, Kind.pizza);
    final before = e.scene.charms.last.x;
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pumpAndSettle();
    expect(e.scene.charms.last.x, greaterThan(before));
    await click(t, find.byTooltip('Duplicate ornament'));
    expect(e.scene.charms.length, presets.first.charms.length + 2);
    await click(t, find.byTooltip('Remove ornament'));
    expect(e.scene.charms.length, presets.first.charms.length + 1);
    final canvas = find.byType(Stage).first;
    final frame = TreeFrame(t.getSize(canvas), e.scene);
    final item = e.scene.charms.first;
    await t.dragFrom(
      t.getTopLeft(canvas) + frame.screen(item),
      const Offset(45, 30),
    );
    await t.pumpAndSettle();
    expect(e.scene.charms.first.x, greaterThan(item.x));
    await click(t, find.byTooltip('Undo'));
    expect(e.scene.charms.first.x, item.x);
    await click(t, find.byTooltip('Redo'));
    expect(e.scene.charms.first.x, greaterThan(item.x));
  });
  testWidgets('the ring handle resizes and turns in one undo step', (t) async {
    final e = await mount(t, const Size(1280, 810));
    final canvas = find.byType(Stage).first;
    final frame = TreeFrame(t.getSize(canvas), e.scene);
    final at = e.scene.charms.indexed.firstWhere(
      (c) => c.$2.kind == Kind.globe,
    );
    await t.tapAt(t.getTopLeft(canvas) + frame.screen(at.$2));
    await t.pumpAndSettle();
    final grip = t.getTopLeft(canvas) + ringHandle(frame, at.$2);
    await t.dragFrom(grip, const Offset(34, 26));
    await t.pumpAndSettle();
    final now = e.scene.charms[at.$1];
    expect(now.scale, greaterThan(at.$2.scale));
    expect((now.x, now.y), (at.$2.x, at.$2.y));
    await click(t, find.byTooltip('Undo'));
    expect(e.scene.charms[at.$1].scale, at.$2.scale);
  });
  testWidgets('painted bauble keeps its pattern, paint and initials', (
    t,
  ) async {
    final e = await mount(t, const Size(390, 844));
    await click(t, find.text('Trim'));
    await click(t, find.text('Paint a bauble'));
    await click(t, find.text('Onion'));
    await click(t, find.text(Pattern.stars.label));
    await t.enterText(find.byType(TextField), 'Harry');
    await t.pump();
    await click(t, find.text('Hang on tree'));
    final made = Scene.decode(e.scene.encode()).charms.last;
    expect(
      (made.kind, made.pattern, made.text),
      (Kind.onion, Pattern.stars, 'Harry'),
    );
  });
  testWidgets('custom name, saved copy and reopen', (t) async {
    final e = await mount(t, const Size(390, 844));
    await click(t, find.text('Trim'));
    await click(t, find.text('Paint a bauble'));
    await t.enterText(find.byType(TextField), 'Harry');
    await t.pump();
    await click(t, find.text('Hang on tree'));
    expect(e.scene.charms.last.text, 'Harry');
    await click(t, find.byTooltip('Done editing'));
    await click(t, find.byTooltip('Keep a copy'));
    await t.enterText(find.byType(TextField), 'Harry’s tree');
    await t.pump();
    await click(t, find.text('Keep it'));
    expect(e.saved.single.name, 'Harry’s tree');
    await click(t, find.byTooltip('Home'));
    await t.ensureVisible(find.text('Sugar rush'));
    await t.drag(find.text('Sugar rush'), const Offset(-700, 0));
    await t.pumpAndSettle();
    await click(t, find.text('Quiet glass'));
    await click(t, find.text('Make it mine'));
    expect(e.scene.tree, Tree.crystal);
    await click(t, find.byTooltip('Home'));
    await click(t, find.text('Harry’s tree').last);
    expect(e.scene.charms.last.text, 'Harry');
  });
  testWidgets('light pen follows the canvas, persists and is undoable', (
    t,
  ) async {
    final e = await mount(t, const Size(390, 844));
    await click(t, find.text('Light'));
    await click(t, find.text('Draw with light'));
    final pad = find.byKey(const Key('light-pad'));
    await t.dragFrom(
      t.getCenter(pad) - const Offset(80, 50),
      const Offset(165, 105),
    );
    await t.pumpAndSettle();
    await click(t, find.byTooltip('Add a heart of lights'));
    await click(t, find.text('Apply'));
    expect(e.scene.trails.length, 2);
    expect(e.scene.trails.first.length, greaterThan(2));
    expect(Scene.decode(e.scene.encode()).trails.last, e.scene.trails.last);
    await click(t, find.byTooltip('Undo'));
    expect(e.scene.trails, isEmpty);
    await click(t, find.byTooltip('Preview tall phone'));
    expect(
      t.getSize(find.byType(Stage).first).aspectRatio,
      closeTo(1440 / 3120, .01),
    );
    await click(t, find.byTooltip('Fill workspace'));
  });
  testWidgets('very short viewport stays bounded and does not overflow', (
    t,
  ) async {
    await mount(t, const Size(1280, 74), enter: false);
    expect(find.text('Boughlight'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets('control characters are excluded from keepsake captions', (
    t,
  ) async {
    final e = await mount(t, const Size(390, 844));
    await click(t, find.text('Trim'));
    await click(t, find.text('Paint a bauble'));
    await t.enterText(find.byType(TextField), 'A\tB\nC');
    await t.pump();
    final caption = t
        .widget<TextField>(find.byType(TextField))
        .controller!
        .text;
    expect(isValidText(caption, 24), isTrue);
    await click(t, find.text('Hang on tree'));
    expect(e.scene.charms.last.text, caption);
    expect(() => Scene.decode(e.scene.encode()), returnsNormally);
  });
  testWidgets('scene code copies from Finish and opens from Home', (t) async {
    String? board;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          board = (call.arguments as Map)['text'] as String;
        }
        return call.method == 'Clipboard.getData' ? {'text': board} : null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final e = await mount(t, const Size(1366, 768), starting: presets[8]);
    await click(t, find.text('Finish'));
    await click(t, find.text('Copy code'));
    expect(Scene.decode(board!).encode(), presets[8].encode());
    await click(t, find.text('Back'));
    await click(t, find.byTooltip('Home'));
    e.start(presets[2]);
    await t.pumpAndSettle();
    // Let the copied message clear; it floats over the same corner.
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    await click(t, find.text('Paste a scene code'));
    await click(t, find.text('Make it mine'));
    expect(e.scene.encode(), presets[8].encode());
  });
  testWidgets(
    'full picture shelf rejects ninth picture without discarding drawing',
    (t) async {
      late Scene starting;
      await t.runAsync(() async {
        final pictures = <Charm>[];
        for (int i = 0; i < maxPictures; i++) {
          final ink = await rasterize(
            portraitSize,
            portraitSize,
            (c) => c.drawColor(Color(0xff000000 + i), BlendMode.src),
          );
          try {
            pictures.add(
              Charm(
                Kind.locket,
                .4,
                .3 + i * .08,
                swatches[i],
                image: base64Encode(await bytesFor(ink)),
              ),
            );
          } finally {
            ink.dispose();
          }
        }
        starting = presets.first.copy(charms: pictures);
      });
      final e = await mount(t, const Size(390, 844), starting: starting);
      await click(t, find.text('Trim'));
      await click(t, find.text('Make a keepsake'));
      expect(find.text('Drag to draw on the glass'), findsOneWidget);
      final pad = find.byKey(const Key('drawing-pad'));
      await t.dragFrom(
        t.getCenter(pad) - const Offset(45, 35),
        const Offset(90, 65),
      );
      await t.pumpAndSettle();
      expect(
        t
            .widget<IconButton>(
              find.descendant(
                of: find.byType(Dialog),
                matching: find.widgetWithIcon(IconButton, Icons.undo_rounded),
              ),
            )
            .onPressed,
        isNotNull,
      );
      expect(
        t
            .widget<FilledButton>(
              find.descendant(
                of: find.byType(Dialog),
                matching: find.widgetWithText(FilledButton, 'Hang on tree'),
              ),
            )
            .onPressed,
        isNotNull,
      );
      await click(t, find.text('Hang on tree'));
      expect(find.byTooltip('Close maker'), findsOneWidget);

      expect(
        find.textContaining('Eight unique pictures per scene'),
        findsOneWidget,
      );
      expect(find.byTooltip('Undo stroke'), findsOneWidget);
      expect(e.scene.images.length, maxPictures);
      expect(e.scene.charms.length, maxPictures);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('preview is free of editor UI and can be exited', (t) async {
    await mount(t, const Size(1080, 700));
    await click(t, find.byTooltip('Full-screen preview'));
    expect(find.text('Trim'), findsNothing);
    expect(find.byTooltip('Undo'), findsNothing);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(find.text('Trim'), findsOneWidget);
  });
  testWidgets('Finish applies, updates and stops the desktop layer', (t) async {
    final calls = <String>[];
    Object? sent;
    bool running = false;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      wallpaperChannel,
      (call) async {
        calls.add(call.method);
        if (call.method == 'apply') {
          sent = call.arguments;
          running = true;
        }
        if (call.method == 'stop') running = false;
        return call.method == 'isRunning' ? running : null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        wallpaperChannel,
        null,
      ),
    );
    await mount(t, const Size(1366, 768), starting: presets[7]);
    await click(t, find.text('Finish'));
    await click(t, find.text('Run on my desktop'));
    // The host still receives the whole scene as one string.
    expect(sent, presets[7].encode());
    expect(find.textContaining('Running behind'), findsOneWidget);
    expect(find.text('Update my desktop'), findsOneWidget);
    await click(t, find.text('Stop live wallpaper'));
    expect(find.text('Run on my desktop'), findsOneWidget);
    expect(calls, containsAllInOrder(['isRunning', 'apply', 'stop']));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  testWidgets(
    'phones lead with their own live format and keep the still',
    (t) async {
      await mount(t, const Size(390, 844));
      await click(t, find.text('Finish'));
      final android = defaultTargetPlatform == TargetPlatform.android;
      expect(
        find.text(android ? 'Set live wallpaper' : 'Save Live Photo'),
        findsOneWidget,
      );
      expect(find.text('Save PNG · 1440 × 3120'), findsOneWidget);
      await click(t, find.byType(Switch));
      expect(t.widget<Switch>(find.byType(Switch)).value, isTrue);
      expect(t.widget<Stage>(find.byType(Stage)).scene.height, .69);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}

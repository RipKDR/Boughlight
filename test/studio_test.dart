import 'dart:convert';

import 'package:boughlight/main.dart';
import 'package:boughlight/pictures.dart';
import 'package:boughlight/scene.dart';
import 'package:boughlight/stage.dart';
import 'package:boughlight/storage.dart';
import 'package:boughlight/trees.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Editor> mount(
  WidgetTester t,
  Size size, {
  double scale = 1,
  Scene? starting,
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
  );
  await t.pumpWidget(Boughlight(editor));
  await t.pumpAndSettle();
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
    const Size(375, 812),
    const Size(844, 390),
    const Size(768, 1024),
    const Size(1366, 768),
  ]) {
    testWidgets('All panels fit ${dims.width} × ${dims.height}', (t) async {
      await mount(t, dims);
      expect(find.text('Still'), findsOneWidget);
      for (final tab in ['Trees', 'Lights', 'Sky', 'Charms', 'Scenes']) {
        await click(t, find.text(tab));
      }
      await click(
        t,
        find.byTooltip('Use wallpaper').evaluate().isEmpty
            ? find.text('Use wallpaper')
            : find.byTooltip('Use wallpaper'),
      );
      expect(find.textContaining('Save PNG'), findsOneWidget);
    });
  }
  testWidgets('accessibility scale and keyboard-sized phone remain usable', (
    t,
  ) async {
    await mount(t, const Size(375, 667), scale: 2);
    for (final tab in ['Scenes', 'Trees', 'Sky', 'Lights', 'Charms']) {
      await click(t, find.text(tab));
    }
    await click(t, find.text('Make a keepsake'));
  });
  testWidgets('oddity, keyboard, duplicate, delete, drag, undo and redo', (
    t,
  ) async {
    final e = await mount(t, const Size(1280, 810));
    await click(t, find.text('Cactus'));
    expect(e.scene.tree, Tree.cactus);
    await click(t, find.text('Charms'));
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
  testWidgets('custom name, saved copy and reopen', (t) async {
    final e = await mount(t, const Size(390, 844));
    await click(t, find.text('Charms'));
    await click(t, find.text('Make a keepsake'));
    await t.enterText(find.byType(TextField), 'Harry');
    await t.pump();
    await click(t, find.text('Hang on tree'));
    expect(e.scene.charms.last.text, 'Harry');
    await click(t, find.text('Scenes'));
    await click(t, find.text('Save copy'));
    await t.enterText(find.byType(TextField), 'Harry’s tree');
    await t.pump();
    await click(t, find.text('Save'));
    expect(e.saved.single.name, 'Harry’s tree');
    await click(t, find.text('Glass chapel'));
    expect(e.scene.tree, Tree.crystal);
    await click(t, find.text('Harry’s tree').first);
    expect(e.scene.charms.last.text, 'Harry');
  });
  testWidgets('light pen follows the canvas, persists and is undoable', (
    t,
  ) async {
    final e = await mount(t, const Size(390, 844));
    await click(t, find.text('Lights'));
    await click(t, find.text('Draw with lights'));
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
    await mount(t, const Size(1280, 74));
    expect(find.text('Boughlight'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets('control characters are excluded from keepsake captions', (
    t,
  ) async {
    final e = await mount(t, const Size(390, 844));
    await click(t, find.text('Charms'));
    await click(t, find.text('Make a keepsake'));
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
      await click(t, find.text('Charms'));
      await click(t, find.text('Make a keepsake'));
      await click(t, find.text('Draw'));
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
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Make a keepsake'),
        ),
        findsOneWidget,
      );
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
    expect(find.text('Boughlight'), findsNothing);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(find.text('Boughlight'), findsOneWidget);
  });
}

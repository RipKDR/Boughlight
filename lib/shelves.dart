import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'maker.dart';
import 'light_pen.dart';
import 'ornaments.dart';
import 'pictures.dart';
import 'scene.dart';
import 'stage.dart';
import 'storage.dart';
import 'style.dart';

void tell(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
    );
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String detail,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: display(23)),
        content: Text(detail),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

Future<void> keepScene(BuildContext context, Editor editor) async {
  if (editor.saved.length >= albumLimit) {
    tell(context, 'Your shelf is full. Remove a saved scene to make room.');
    return;
  }
  var value = editor.scene.name;
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => AlertDialog(
        title: Text('Save a copy', style: display(24)),
        content: TextFormField(
          initialValue: value,
          autofocus: true,
          maxLength: 32,
          decoration: const InputDecoration(labelText: 'Scene name'),
          onChanged: (v) => update(() => value = v),
          onFieldSubmitted: (v) {
            if (v.trim().isNotEmpty) Navigator.pop(ctx, v);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: value.trim().isEmpty
                ? null
                : () => Navigator.pop(ctx, value),
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
  if (name == null || !context.mounted) return;
  try {
    editor.keep(name);
    await editor.flush();
    if (context.mounted && !editor.saveFailed) {
      tell(context, 'Saved “${name.trim()}” to Scenes.');
    }
  } on FormatException catch (e) {
    if (context.mounted) tell(context, e.message);
  }
}

class Looks extends StatelessWidget {
  const Looks(this.editor, this.open, {super.key});
  final Editor editor;
  final ValueChanged<Scene> open;
  Future<void> _copy(BuildContext context) async {
    final s = editor.scene;
    if ((s.images.isNotEmpty || s.charms.any((c) => c.text.isNotEmpty)) &&
        !await confirm(
          context,
          'Include keepsakes?',
          'Your scene code includes the text, drawings and cropped photos on this tree. Only share it with people you trust.',
          'Copy code',
        )) {
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: s.encode()));
      if (context.mounted) {
        tell(
          context,
          'Scene code copied. Paste it in Scenes on another device.',
        );
      }
    } catch (_) {
      if (context.mounted) {
        tell(context, 'Clipboard not available. Check permissions.');
      }
    }
  }

  Future<void> _paste(BuildContext context) async {
    try {
      final raw = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
      if (raw == null) throw const FormatException('Empty clipboard');
      final s = Scene.decode(raw);
      final images = await loadPictures(s);
      disposePictures(images);
      if (context.mounted) open(s);
    } catch (_) {
      if (context.mounted) {
        tell(context, 'Copy a valid Boughlight scene code first.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = editor.saved;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            FilledButton.icon(
              onPressed: () => keepScene(context, editor),
              icon: const Icon(Icons.bookmark_add_outlined, size: 18),
              label: const Text('Save copy'),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.casino_outlined, size: 19),
              label: const Text('Surprise me'),
              onPressed: () => open(remix(math.Random().nextInt(0x7fffffff))),
            ),
          ],
        ),
        if (saved.isNotEmpty) ...[
          Section('My scenes  ·  ${saved.length}/$albumLimit'),
          for (final (i, s) in saved.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              onTap: () => open(s),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 54,
                  height: 54,
                  child: Stage(s, paused: true),
                ),
              ),
              title: Text(
                s.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: label,
              ),
              subtitle: Text(
                '${s.tree.label} · ${s.charms.length} ornaments',
                style: caption,
              ),
              trailing: IconButton(
                tooltip: 'Delete ${s.name}',
                onPressed: () async {
                  if (await confirm(
                    context,
                    'Delete “${s.name}”?',
                    'Only the saved copy will be removed. Your open design will not change.',
                    'Delete',
                  )) {
                    if (context.mounted) editor.forget(i);
                  }
                },
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ),
        ],
        const Section('The collection'),
        ChipGrid(
          minWidth: 132,
          gap: 12,
          children: [
            for (final s in presets)
              Option(
                s.name,
                selected: s == editor.scene,
                full: true,
                height: 141,
                art: CustomPaint(painter: Miniature(s)),
                onTap: () => open(s),
              ),
          ],
        ),
        const Section('Take a design with you'),
        const Text(
          'Copy a scene code to move an editable design between devices. Nothing uploads to Boughlight.',
          style: caption,
        ),
        const SizedBox(height: 9),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: () => _copy(context),
              label: const Text('Copy code'),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.paste_rounded, size: 18),
              onPressed: () => _paste(context),
              label: const Text('Paste code'),
            ),
          ],
        ),
      ],
    );
  }
}

class Trees extends StatelessWidget {
  const Trees(this.editor, {super.key});
  final Editor editor;
  @override
  Widget build(BuildContext context) {
    final s = editor.scene;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChipGrid(
          minWidth: 68,
          children: [
            for (final t in Tree.values)
              Option(
                t.label,
                selected: s.tree == t,
                height: MediaQuery.sizeOf(context).height < 690 ? 52 : 65,
                art: CustomPaint(
                  painter: Miniature(
                    presets.firstWhere((p) => p.tree == t),
                    treeOnly: true,
                  ),
                ),
                onTap: () => editor.apply(s.copy(tree: t)),
              ),
          ],
        ),
        const Section('Foliage & finish'),
        Paints(greens, s.foliage, (v) => editor.apply(s.copy(foliage: v))),
        const Section('Tree topper'),
        ChipGrid(
          minWidth: 86,
          children: [
            for (final t in Topper.values)
              Option(
                t.label,
                selected: s.topper == t,
                onTap: () => editor.apply(s.copy(topper: t)),
              ),
          ],
        ),
        Section(
          'Composition',
          trailing: TextButton(
            onPressed: () => editor.apply(s.copy(height: .69, shift: 0)),
            child: const Text('Room for clock'),
          ),
        ),
        Tune(
          'Size',
          s.height,
          (v) => editor.preview(s.copy(height: v)),
          low: .5,
          onEnd: editor.end,
        ),
        Tune(
          'Position',
          s.shift,
          (v) => editor.preview(s.copy(shift: v)),
          low: -1,
          onEnd: editor.end,
          unit: s.shift.abs() < .01
              ? 'Centre'
              : '${(s.shift.abs() * 100).round()}% ${s.shift < 0 ? 'L' : 'R'}',
        ),
        const Text(
          'Move the tree aside for desktop icons or shrink it for a Lock Screen.',
          style: caption,
        ),
      ],
    );
  }
}

class Illumination extends StatelessWidget {
  const Illumination(this.editor, {super.key});
  final Editor editor;
  @override
  Widget build(BuildContext context) {
    final s = editor.scene;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: () async {
            final edited = await showDialog<Scene>(
              context: context,
              builder: (_) => LightPen(s),
            );
            if (context.mounted && edited != null) editor.apply(edited);
          },
          icon: const Icon(Icons.gesture_rounded, color: butter),
          label: const Text('Draw with lights'),
        ),
        const SizedBox(height: 14),
        ChipGrid(
          minWidth: 122,
          children: [
            for (final l in Lights.values)
              Option(
                l.label,
                height: 42,
                selected: l == s.lights,
                art: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final v in l.colors)
                      Container(
                        width: 15,
                        height: 15,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: Color(v),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: fade(Color(v), .56),
                              blurRadius: 11,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                onTap: () => editor.apply(s.copy(lights: l)),
              ),
          ],
        ),
        const Section('Garland'),
        ChipGrid(
          minWidth: 68,
          children: [
            for (final g in Garland.values)
              Option(
                g.label,
                selected: g == s.garland,
                onTap: () => editor.apply(s.copy(garland: g)),
              ),
          ],
        ),
        const Section('Glow & movement'),
        Tune(
          'Glow',
          s.glow,
          (v) => editor.preview(s.copy(glow: v)),
          onEnd: editor.end,
        ),
        _Speed(editor),
      ],
    );
  }
}

class _Speed extends StatelessWidget {
  const _Speed(this.editor);
  final Editor editor;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Tune(
        'Motion',
        editor.scene.speed,
        (v) => editor.preview(editor.scene.copy(speed: v)),
        high: 1.5,
        onEnd: editor.end,
        unit: editor.scene.speed == 0
            ? 'Still'
            : '${editor.scene.speed.toStringAsFixed(2)}×',
      ),
      Text(
        MediaQuery.disableAnimationsOf(context)
            ? 'Your device has reduced motion on. Preview stays still.'
            : 'Motion controls the whole scene. Set it to zero for a still wallpaper.',
        style: caption,
      ),
    ],
  );
}

class Skies extends StatelessWidget {
  const Skies(this.editor, {super.key});
  final Editor editor;
  @override
  Widget build(BuildContext context) {
    final s = editor.scene;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChipGrid(
          minWidth: 94,
          children: [
            for (final sky in Sky.values)
              Option(
                sky.label,
                full: true,
                height: 64,
                selected: sky == s.sky,
                art: CustomPaint(
                  painter: Miniature(
                    presets.firstWhere((e) => e.sky == sky),
                    skyOnly: true,
                  ),
                ),
                onTap: () => editor.apply(s.copy(sky: sky)),
              ),
          ],
        ),
        const Section('Weather'),
        ChipGrid(
          minWidth: 84,
          children: [
            for (final w in Weather.values)
              Option(
                w.label,
                selected: w == s.weather,
                onTap: () => editor.apply(s.copy(weather: w)),
              ),
          ],
        ),
        const SizedBox(height: 11),
        Tune(
          'Density',
          s.amount,
          (v) => editor.preview(s.copy(amount: v)),
          disabled: s.weather == Weather.clear,
          onEnd: editor.end,
        ),
        _Speed(editor),
      ],
    );
  }
}

Future<void> chooseLayer(
  BuildContext context,
  Scene scene,
  ValueChanged<int> select,
) async {
  final result = await showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: panel,
    builder: (ctx) => SafeArea(
      child: Column(
        children: [
          Text('On your tree', style: display(22)),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              itemCount: scene.charms.length,
              itemBuilder: (context, i) {
                final idx = scene.charms.length - i - 1;
                final c = scene.charms[idx];
                return ListTile(
                  leading: SizedBox.square(
                    dimension: 45,
                    child: c.image.isEmpty
                        ? CustomPaint(painter: CharmIcon(c))
                        : ClipOval(child: Image.memory(base64Decode(c.image))),
                  ),
                  title: Text(c.label),
                  subtitle: Text('Layer ${idx + 1}', style: caption),
                  onTap: () => Navigator.pop(ctx, idx),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
  if (result != null && context.mounted) select(result);
}

class Charms extends StatefulWidget {
  const Charms(this.editor, this.selected, this.select, {super.key});
  final Editor editor;
  final int? selected;
  final ValueChanged<int?> select;
  @override
  State<Charms> createState() => _CharmsState();
}

class _CharmsState extends State<Charms> {
  Editor get editor => widget.editor;
  Scene get scene => editor.scene;
  int _color = swatches.first;
  bool _odd = false;
  void _hang(Charm item) {
    try {
      final p = scene.nextSpot();
      final next = scene.add(item.copy(x: p.dx, y: p.dy));
      editor.apply(next);
      widget.select(next.charms.length - 1);
    } on FormatException catch (e) {
      tell(context, e.message);
    }
  }

  String? _capacity(Charm charm, int? index) {
    try {
      if (index == null) {
        final p = scene.nextSpot();
        scene.add(charm.copy(x: p.dx, y: p.dy));
      } else {
        final next = scene.replace(index, charm);
        if (next.images.length > maxPictures) {
          return 'Eight unique pictures per scene. Remove a picture to make another.';
        }
      }
      return null;
    } on FormatException catch (e) {
      return e.message;
    }
  }

  Future<void> _craft([int? index]) async {
    if (index == null && scene.charms.length >= maxCharms) {
      tell(context, 'Make room by removing an ornament.');
      return;
    }
    final result = await showDialog<Charm>(
      context: context,
      builder: (_) => Maker(
        previous: index == null ? null : scene.charms[index],
        validate: (charm) => _capacity(charm, index),
      ),
    );
    if (!mounted || result == null) return;
    if (index == null) {
      _hang(result);
    } else {
      final next = scene.replace(index, result);
      if (next.images.length > maxPictures) {
        tell(context, 'Remove a picture before making another.');
        return;
      }
      editor.apply(next);
    }
  }

  Widget _inspect(int index) {
    final s = scene;
    final c = s.charms[index];
    void edit(Charm next) => editor.apply(s.replace(index, next));
    void slide(Charm next) => editor.preview(s.replace(index, next));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SizedBox.square(
              dimension: 48,
              child: c.image.isEmpty
                  ? CustomPaint(painter: CharmIcon(c))
                  : ClipOval(child: Image.memory(base64Decode(c.image))),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                c.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: display(21),
              ),
            ),
            IconButton(
              tooltip: 'Duplicate ornament',
              onPressed: () => _hang(c),
              icon: const Icon(Icons.copy_rounded),
            ),
            IconButton(
              tooltip: 'Remove ornament',
              onPressed: () {
                widget.select(null);
                editor.apply(s.remove(index));
              },
              icon: const Icon(Icons.delete_outline_rounded, color: rose),
            ),
          ],
        ),
        const SizedBox(height: 5),
        const Text(
          'Drag on the tree, or use the position controls.',
          style: caption,
        ),
        const SizedBox(height: 6),
        Tune(
          'Size',
          c.scale,
          (v) => slide(c.copy(scale: v)),
          low: .45,
          high: 2.3,
          onEnd: editor.end,
        ),
        Tune(
          'Turn',
          c.angle,
          (v) => slide(c.copy(angle: v)),
          low: -math.pi,
          high: math.pi,
          unit: '${(c.angle * 180 / math.pi).round()}°',
          onEnd: editor.end,
        ),
        Paints(swatches, c.color, (v) => edit(c.copy(color: v))),
        if (c.kind == Kind.locket)
          OutlinedButton.icon(
            onPressed: () => _craft(index),
            icon: const Icon(Icons.edit_outlined),
            label: Text(c.image.isEmpty ? 'Change text' : 'Replace keepsake'),
          ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Position & layers', style: label),
          children: [
            Tune(
              'Across',
              c.x,
              (v) => slide(c.copy(x: v)),
              low: .045,
              high: .955,
              onEnd: editor.end,
            ),
            Tune(
              'Down',
              c.y,
              (v) => slide(c.copy(y: v)),
              low: .045,
              high: .955,
              onEnd: editor.end,
            ),
            Wrap(
              children: [
                TextButton.icon(
                  onPressed: index == 0
                      ? null
                      : () {
                          final all = List.of(s.charms)
                            ..removeAt(index)
                            ..insert(0, c);
                          editor.apply(s.copy(charms: all));
                          widget.select(0);
                        },
                  icon: const Icon(Icons.flip_to_back),
                  label: const Text('To back'),
                ),
                TextButton.icon(
                  onPressed: index == s.charms.length - 1
                      ? null
                      : () {
                          final all = List.of(s.charms)
                            ..removeAt(index)
                            ..add(c);
                          editor.apply(s.copy(charms: all));
                          widget.select(all.length - 1);
                        },
                  icon: const Icon(Icons.flip_to_front),
                  label: const Text('To front'),
                ),
              ],
            ),
          ],
        ),
        FilledButton.icon(
          onPressed: () => widget.select(null),
          icon: const Icon(Icons.check_rounded),
          label: const Text('Done editing'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final idx = widget.selected;
    if (idx != null && idx < scene.charms.length) return _inspect(idx);
    final crafted = scene.charms.where((c) => c.kind == Kind.locket).toSet();
    final kinds = Kind.values.sublist(_odd ? 12 : 0, _odd ? 24 : 12);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          icon: const Icon(Icons.draw_outlined),
          onPressed: _craft,
          label: const Text('Make a keepsake'),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 10),
          child: Text(
            'Turn a photo, a drawing or a few letters into glass.',
            style: caption,
          ),
        ),
        if (crafted.isNotEmpty) ...[
          const Section('Hang another', top: 4),
          SizedBox(
            height: 58,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final c in crafted)
                  IconButton(
                    tooltip: 'Add ${c.label}',
                    onPressed: () => _hang(c),
                    icon: SizedBox.square(
                      dimension: 44,
                      child: c.image.isEmpty
                          ? CustomPaint(painter: CharmIcon(c))
                          : ClipOval(
                              child: Image.memory(base64Decode(c.image)),
                            ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 6),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Classics')),
            ButtonSegment(value: true, label: Text('Oddities')),
          ],
          showSelectedIcon: false,
          selected: {_odd},
          onSelectionChanged: (next) => setState(() => _odd = next.first),
        ),
        const SizedBox(height: 12),
        ChipGrid(
          minWidth: 72,
          children: [
            for (final k in kinds)
              Option(
                k.label,
                height: 46,
                art: CustomPaint(painter: CharmIcon(Charm(k, .5, .5, _color))),
                onTap: () => _hang(Charm(k, .5, .5, _color)),
              ),
          ],
        ),
        const Section('Starting colour'),
        Paints(swatches, _color, (v) => setState(() => _color = v)),
        const SizedBox(height: 12),
        if (scene.charms.isNotEmpty)
          TextButton.icon(
            onPressed: () async {
              if (await confirm(
                    context,
                    'Clear ornaments?',
                    'Your tree, lights and scenery will stay. You can undo this.',
                    'Clear',
                  ) &&
                  context.mounted) {
                editor.apply(scene.copy(charms: []));
              }
            },
            icon: const Icon(Icons.layers_clear_outlined),
            label: const Text('Clear ornaments'),
          ),
      ],
    );
  }
}

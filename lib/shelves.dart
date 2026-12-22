import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'light_pen.dart';
import 'ornaments.dart';
import 'pictures.dart';
import 'scene.dart';
import 'stage.dart';
import 'storage.dart';
import 'style.dart';
import 'trees.dart';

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
    tell(context, 'Your shelf is full. Remove a design to make room.');
    return;
  }
  var value = editor.scene.name;
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => AlertDialog(
        title: Text('Keep a copy', style: display(24)),
        content: SingleChildScrollView(
          child: TextFormField(
            initialValue: value,
            autofocus: true,
            maxLength: 32,
            decoration: const InputDecoration(labelText: 'Name this design'),
            onChanged: (v) => update(() => value = v),
            onFieldSubmitted: (v) {
              if (v.trim().isNotEmpty) Navigator.pop(ctx, v);
            },
          ),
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
            child: const Text('Keep it'),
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
      tell(context, 'Kept “${name.trim()}” on your shelf.');
    }
  } on FormatException catch (e) {
    if (context.mounted) tell(context, e.message);
  }
}

Future<bool> copyCode(BuildContext context, Scene s) async {
  if ((s.images.isNotEmpty || s.charms.any((c) => c.text.isNotEmpty)) &&
      !await confirm(
        context,
        'Include keepsakes?',
        'Your scene code includes the text, drawings and cropped photos on this tree. Only share it with people you trust.',
        'Copy code',
      )) {
    return false;
  }
  try {
    await Clipboard.setData(ClipboardData(text: s.encode()));
    if (context.mounted) {
      tell(
        context,
        'Scene code copied. Paste it on Boughlight’s start screen anywhere.',
      );
    }
    return true;
  } catch (_) {
    if (context.mounted) {
      tell(context, 'Clipboard not available. Check permissions.');
    }
    return false;
  }
}

Future<Scene?> pasteCode(BuildContext context) async {
  try {
    final raw = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (raw == null) throw const FormatException('Empty clipboard');
    final s = Scene.decode(raw.trim());
    disposePictures(await loadPictures(s));
    return s;
  } catch (_) {
    if (context.mounted) {
      tell(context, 'Copy a Boughlight scene code first, then paste it here.');
    }
    return null;
  }
}

// ------------------------------------------------------------------ Trimmings

enum Family {
  classics('Classics'),
  folk('Folk'),
  glass('Painted glass'),
  oddities('Oddities');

  const Family(this.label);
  final String label;

  List<(String, Charm)> pieces(int color) {
    Charm of(Kind k) => Charm(k, .5, .5, color);
    return switch (this) {
      classics => [
        for (final k in Kind.values.sublist(0, 12)) (k.label, of(k)),
      ],
      oddities => [
        for (final k in Kind.values.sublist(12, 24)) (k.label, of(k)),
      ],
      folk => [
        for (final k in Kind.values.sublist(Kind.horse.index)) (k.label, of(k)),
      ],
      glass => [
        for (final (name, kind, pattern) in const [
          ('Fair Isle', Kind.globe, Pattern.nordic),
          ('Sprig', Kind.onion, Pattern.sprig),
          ('Humbug', Kind.tear, Pattern.candy),
          ('Snow cap', Kind.acorn, Pattern.frost),
          ('Night sky', Kind.globe, Pattern.stars),
          ('Harlequin', Kind.gem, Pattern.plain),
          ('Polka heart', Kind.heart, Pattern.dots),
          ('Gingham', Kind.globe, Pattern.check),
          ('Zigzag bell', Kind.bell, Pattern.zigzag),
          ('Teardrop', Kind.tear, Pattern.plain),
          ('Onion dome', Kind.onion, Pattern.plain),
          ('Acorn', Kind.acorn, Pattern.plain),
        ])
          (name, of(kind).copy(pattern: pattern)),
      ],
    };
  }
}

// What the trimmings tray remembers between its small and large sizes.
class TrimKit extends ChangeNotifier {
  Family _family = Family.classics;
  int _color = swatches.first;
  Family get family => _family;
  int get color => _color;
  set family(Family v) {
    _family = v;
    notifyListeners();
  }

  set color(int v) {
    _color = v;
    notifyListeners();
  }
}

class CharmArt extends StatelessWidget {
  const CharmArt(this.charm, {super.key});
  final Charm charm;
  @override
  Widget build(BuildContext context) => charm.image.isEmpty
      ? CustomPaint(painter: CharmIcon(charm), size: Size.infinite)
      : Padding(
          padding: const EdgeInsets.all(5),
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: gold, width: 2.5),
                ),
                child: ClipOval(
                  child: Image.memory(
                    base64Decode(charm.image),
                    gaplessPlayback: true,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),
        );
}

// A sideways tray of choices that opens on whatever is already chosen.
class Strip extends StatefulWidget {
  const Strip({
    super.key,
    required this.children,
    this.width = 94,
    this.start = 0,
  });
  final List<Widget> children;
  final double width;
  final int start;
  @override
  State<Strip> createState() => _StripState();
}

class _StripState extends State<Strip> {
  late final _scroll = ScrollController(
    initialScrollOffset: math.max(0, (widget.start - 1.5) * (widget.width + 9)),
  );
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView.separated(
    controller: _scroll,
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    itemCount: widget.children.length,
    separatorBuilder: (_, _) => const SizedBox(width: 9),
    itemBuilder: (_, i) => SizedBox(
      width: widget.width,
      child: Align(alignment: Alignment.topCenter, child: widget.children[i]),
    ),
  );
}

// Long-press lifts an ornament out of the tray and onto the tree.
class _Liftable extends StatelessWidget {
  const _Liftable(this.charm, {required this.child});
  final Charm charm;
  final Widget child;
  @override
  Widget build(BuildContext context) => LongPressDraggable<Charm>(
    data: charm,
    delay: const Duration(milliseconds: 220),
    dragAnchorStrategy: pointerDragAnchorStrategy,
    feedback: FractionalTranslation(
      translation: const Offset(-.5, -.5),
      child: SizedBox.square(dimension: 84, child: CharmArt(charm)),
    ),
    childWhenDragging: Opacity(opacity: .4, child: child),
    child: child,
  );
}

class TreePanel extends StatelessWidget {
  const TreePanel(this.editor, {super.key, this.compact = false});
  final Editor editor;
  final bool compact;
  static const _order = [
    Tree.fir,
    Tree.manor,
    Tree.stag,
    Tree.balloon,
    Tree.candles,
    Tree.frost,
    Tree.ribbon,
    Tree.orbit,
    Tree.paper,
    Tree.cactus,
    Tree.crystal,
    Tree.coral,
  ];
  @override
  Widget build(BuildContext context) {
    final s = editor.scene;
    final options = [
      for (final t in _order)
        Option(
          t.label,
          selected: s.tree == t,
          height: compact ? 76 : 96,
          art: CustomPaint(
            painter: Miniature(
              presets.firstWhere((p) => p.tree == t).copy(height: .96),
              treeOnly: true,
            ),
          ),
          onTap: () => editor.apply(s.onTree(t)),
        ),
    ];
    if (compact) {
      return Strip(start: _order.indexOf(s.tree), children: options);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChipGrid(minWidth: 92, children: options),
        const Section('Colour'),
        Paints(greens, s.foliage, (v) => editor.apply(s.copy(foliage: v))),
        Fold(
          'Topper',
          value: s.topper.label,
          open: true,
          child: ChipGrid(
            minWidth: 82,
            children: [
              for (final t in Topper.values)
                Option(
                  t.label,
                  height: 62,
                  selected: s.topper == t,
                  art: CustomPaint(painter: _TopperArt(t, s.lights)),
                  onTap: () => editor.apply(s.copy(topper: t)),
                ),
            ],
          ),
        ),
        Fold(
          'Size and place',
          value: '${(s.height * 100).round()}%',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton(
                    onPressed: () =>
                        editor.apply(s.copy(height: .69, shift: 0)),
                    child: const Text('Room for a clock'),
                  ),
                  OutlinedButton(
                    onPressed: () =>
                        editor.apply(s.copy(height: .88, shift: .55)),
                    child: const Text('Room for icons'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class TrimPanel extends StatelessWidget {
  const TrimPanel(
    this.editor,
    this.kit, {
    super.key,
    required this.hang,
    required this.paint,
    required this.craft,
    required this.select,
    this.compact = false,
  });
  final Editor editor;
  final TrimKit kit;
  final ValueChanged<Charm> hang;
  final VoidCallback paint, craft;
  final ValueChanged<int?> select;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scene = editor.scene;
    final mine = {
      for (final c in scene.charms)
        if (c.image.isNotEmpty || c.text.isNotEmpty)
          '${c.kind}${c.image}${c.text}${c.color}': c,
    }.values;
    final height = compact ? 76.0 : 78.0;
    final pieces = [
      for (final (name, piece) in kit.family.pieces(kit.color))
        _Liftable(
          piece,
          child: Option(
            name,
            height: height,
            art: CharmArt(piece),
            onTap: () => hang(piece),
          ),
        ),
    ];
    final reuse = [
      for (final c in mine)
        _Liftable(
          c,
          child: Option(
            c.text.isEmpty ? 'Hang again' : c.text,
            height: height,
            art: CharmArt(c),
            onTap: () => hang(c),
          ),
        ),
    ];
    final studio = [
      Option(
        'Paint a bauble',
        height: height,
        backdrop: const [Color(0xff8e2f3b), Color(0xff4e1721)],
        art: const CharmArt(
          Charm(
            Kind.onion,
            .5,
            .5,
            0xffffae46,
            pattern: Pattern.nordic,
            accent: 0xff7d2230,
          ),
        ),
        onTap: paint,
      ),
      Option(
        'Make a keepsake',
        height: height,
        backdrop: const [Color(0xff2f6d5b), Color(0xff14342f)],
        art: const _KeepsakeArt(),
        onTap: craft,
      ),
    ];
    if (compact) {
      return Strip(
        key: ValueKey(kit.family),
        children: [...studio, ...reuse, ...pieces],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChipGrid(minWidth: 130, children: studio),
        if (reuse.isNotEmpty) ...[
          const Section('Made by you'),
          ChipGrid(minWidth: 72, children: reuse),
        ],
        const SizedBox(height: 18),
        FamilyTabs(kit),
        const SizedBox(height: 12),
        ChipGrid(minWidth: 82, children: pieces),
        const SizedBox(height: 10),
        const Text(
          'Pick to hang. Press and hold to place it yourself.',
          style: caption,
        ),
        const Section('Colour'),
        Paints(swatches, kit.color, (v) => kit.color = v),
        Fold(
          'On the tree',
          value: scene.charms.isEmpty ? 'Bare' : '${scene.charms.length}',
          child: scene.charms.isEmpty
              ? const Text(
                  'Nothing hung yet. Pick something above, or roll the dice for a whole set.',
                  style: caption,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        for (final (i, c)
                            in scene.charms.indexed.toList().reversed)
                          IconButton(
                            tooltip: 'Edit ${c.label}, layer ${i + 1}',
                            onPressed: () => select(i),
                            style: IconButton.styleFrom(backgroundColor: tile),
                            icon: SizedBox.square(
                              dimension: 34,
                              child: CharmArt(c),
                            ),
                          ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: berry),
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
                        icon: const Icon(Icons.layers_clear_outlined, size: 19),
                        label: const Text('Clear ornaments'),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class FamilyTabs extends StatelessWidget {
  const FamilyTabs(this.kit, {super.key});
  final TrimKit kit;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final f in Family.values)
          Semantics(
            selected: f == kit.family,
            child: InkWell(
              borderRadius: pill,
              onTap: () => kit.family = f,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 11,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        width: 2.5,
                        color: f == kit.family ? ember : Colors.transparent,
                      ),
                    ),
                  ),
                  child: Text(
                    f.label,
                    style: label.copyWith(
                      color: f == kit.family ? textColor : soft,
                      fontSize: 14.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

// Edits one ornament that is already on the tree.
class Inspector extends StatelessWidget {
  const Inspector(
    this.editor,
    this.index, {
    super.key,
    required this.select,
    required this.hang,
    required this.customise,
    this.compact = false,
  });
  final Editor editor;
  final int index;
  final ValueChanged<int?> select;
  final ValueChanged<Charm> hang;
  final ValueChanged<int> customise;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final s = editor.scene;
    final c = s.charms[index];
    void slide(Charm next) => editor.preview(s.replace(index, next));
    final size = Tune(
      'Size',
      c.scale,
      (v) => slide(c.copy(scale: v)),
      low: .45,
      high: 2.3,
      onEnd: editor.end,
    );
    final paints = Paints(
      swatches,
      c.color,
      (v) => editor.apply(s.replace(index, c.copy(color: v))),
      strip: compact,
    );
    final special = c.kind.blown || c.kind == Kind.locket;
    if (compact) {
      return ListView(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        children: [paints, size],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 74,
              height: 74,
              decoration: const BoxDecoration(
                color: pine,
                borderRadius: cardRadius,
              ),
              child: CharmArt(c),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'Drag it on the tree. Pull the gold handle to resize and turn it.',
                style: caption,
              ),
            ),
          ],
        ),
        if (special) ...[
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => customise(index),
            icon: const Icon(Icons.brush_outlined, size: 19),
            label: Text(
              c.kind == Kind.locket ? 'Change keepsake' : 'Paint this bauble',
            ),
          ),
        ],
        const Section('Colour'),
        paints,
        const SizedBox(height: 8),
        size,
        Tune(
          'Turn',
          c.angle,
          (v) => slide(c.copy(angle: v)),
          low: -math.pi,
          high: math.pi,
          unit: '${(c.angle * 180 / math.pi).round()}°',
          onEnd: editor.end,
        ),
        Fold(
          'Position and layers',
          value: 'Layer ${index + 1} of ${s.charms.length}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                            select(0);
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
                            select(all.length - 1);
                          },
                    icon: const Icon(Icons.flip_to_front),
                    label: const Text('To front'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------- Light

class LightPanel extends StatelessWidget {
  const LightPanel(this.editor, {super.key, this.compact = false});
  final Editor editor;
  final bool compact;
  Future<void> _draw(BuildContext context) async {
    final edited = await showDialog<Scene>(
      context: context,
      builder: (_) => LightPen(editor.scene),
    );
    if (context.mounted && edited != null) editor.apply(edited);
  }

  @override
  Widget build(BuildContext context) {
    final s = editor.scene;
    final height = compact ? 76.0 : 70.0;
    final palettes = [
      for (final l in Lights.values)
        Option(
          l.label,
          height: height,
          selected: l == s.lights,
          art: CustomPaint(painter: _SwagArt(l, Garland.bulbs)),
          onTap: () => editor.apply(s.copy(lights: l)),
        ),
    ];
    final pen = Option(
      'Draw with light',
      height: height,
      backdrop: const [Color(0xff8e2f3b), Color(0xff4e1721)],
      art: CustomPaint(painter: _HeartArt(s.lights)),
      onTap: () => _draw(context),
    );
    if (compact) {
      return Strip(
        width: 98,
        start: s.lights.index,
        children: [pen, ...palettes],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChipGrid(minWidth: 122, children: palettes),
        const SizedBox(height: 14),
        Tune(
          'Glow',
          s.glow,
          (v) => editor.preview(s.copy(glow: v)),
          onEnd: editor.end,
        ),
        const Section('Garland'),
        ChipGrid(
          minWidth: 72,
          children: [
            for (final g in Garland.values)
              Option(
                g.label,
                height: 58,
                selected: g == s.garland,
                art: CustomPaint(painter: _SwagArt(s.lights, g)),
                onTap: () => editor.apply(s.copy(garland: g)),
              ),
          ],
        ),
        const Section('By hand'),
        pen,
        Fold('Movement', value: _pace(s), child: _Speed(editor)),
      ],
    );
  }
}

String _pace(Scene s) => s.speed == 0
    ? 'Still'
    : s.speed < .5
    ? 'Slow'
    : s.speed < 1
    ? 'Gentle'
    : 'Lively';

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
        still(context)
            ? 'Your device has reduced motion on. Preview stays still.'
            : 'Moves lights and weather together. Zero gives a still wallpaper.',
        style: caption,
      ),
    ],
  );
}

// ---------------------------------------------------------------------- World

class WorldPanel extends StatelessWidget {
  const WorldPanel(this.editor, {super.key, this.compact = false});
  final Editor editor;
  final bool compact;
  static const _order = [
    Sky.village,
    Sky.town,
    Sky.parlour,
    Sky.sugar,
    Sky.aurora,
    Sky.dusk,
    Sky.cosmos,
    Sky.desert,
    Sky.tide,
    Sky.noir,
    Sky.dawn,
  ];
  @override
  Widget build(BuildContext context) {
    final s = editor.scene;
    final worlds = [
      for (final sky in _order)
        Option(
          sky.label,
          height: compact ? 76 : 84,
          selected: sky == s.sky,
          art: CustomPaint(
            painter: Miniature(
              presets.firstWhere((e) => e.sky == sky),
              skyOnly: true,
            ),
          ),
          onTap: () => editor.apply(s.copy(sky: sky)),
        ),
    ];
    if (compact) {
      return Strip(width: 98, start: _order.indexOf(s.sky), children: worlds);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChipGrid(minWidth: 96, children: worlds),
        const Section('Weather'),
        ChipGrid(
          minWidth: 82,
          children: [
            for (final w in Weather.values)
              Option(
                w.label,
                height: 54,
                selected: w == s.weather,
                art: CustomPaint(painter: _WeatherArt(w)),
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
        Fold('Movement', value: _pace(s), child: _Speed(editor)),
      ],
    );
  }
}

// ------------------------------------------------------------------ Tray art

class _TopperArt extends CustomPainter {
  const _TopperArt(this.topper, this.lights);
  final Topper topper;
  final Lights lights;
  @override
  void paint(Canvas c, Size size) {
    c.translate(size.width / 2, size.height / 2);
    c.scale(size.shortestSide / 190);
    if (topper == Topper.none) {
      c.drawCircle(Offset.zero, 34, pen(fade(chalk, .5), 5));
      c.drawLine(
        const Offset(-24, 24),
        const Offset(24, -24),
        pen(fade(chalk, .5), 5),
      );
      return;
    }
    c.translate(0, -63);
    drawTop(c, topper, Color(lights.colors.first));
  }

  @override
  bool shouldRepaint(_TopperArt old) =>
      old.topper != topper || old.lights != lights;
}

class _SwagArt extends CustomPainter {
  const _SwagArt(this.lights, this.garland);
  final Lights lights;
  final Garland garland;
  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    Offset at(double t, int row) => Offset(
      w * (t * 1.16 - .08),
      h * (.16 + row * .4) + math.sin(t * math.pi) * h * .3,
    );
    for (int row = 0; row < 2; row++) {
      if (garland == Garland.none) break;
      final p = Path();
      for (int i = 0; i <= 24; i++) {
        final o = at(i / 24, row);
        i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
        if (garland == Garland.pearl) c.drawCircle(o, 2.6, fill(ivory));
      }
      if (garland == Garland.bow) {
        c.drawPath(p, pen(const Color(0xffa92c44), 7));
        c.drawPath(p, pen(gold, 1.6));
      } else {
        c.drawPath(p, pen(fade(gold, .6), 1.4));
      }
      final n = garland == Garland.bulbs ? 7 : 5;
      for (int i = 0; i <= n; i++) {
        final o = at((i + .3) / n, row);
        final color = Color(lights.colors[(i + row) % lights.colors.length]);
        glow(c, o, 17, color, .85);
        c.drawCircle(o, 3.4, fill(color));
        c.drawCircle(o, 1.7, fill(white));
      }
    }
    if (garland == Garland.none) {
      c.drawLine(
        Offset(w * .3, h * .5),
        Offset(w * .7, h * .5),
        pen(fade(chalk, .5), 2),
      );
    }
  }

  @override
  bool shouldRepaint(_SwagArt old) =>
      old.lights != lights || old.garland != garland;
}

class _HeartArt extends CustomPainter {
  const _HeartArt(this.lights);
  final Lights lights;
  @override
  void paint(Canvas c, Size size) {
    c.translate(size.width / 2, size.height * .5);
    final k = size.shortestSide / 42;
    for (int i = 0; i < 22; i++) {
      final a = i * math.pi / 11;
      final p = Offset(
        16 * math.pow(math.sin(a), 3).toDouble(),
        -(13 * math.cos(a) -
            5 * math.cos(2 * a) -
            2 * math.cos(3 * a) -
            math.cos(4 * a)),
      );
      final color = Color(lights.colors[i % lights.colors.length]);
      glow(c, p * k, 9, color, .8);
      c.drawCircle(p * k, 2.2, fill(white));
    }
  }

  @override
  bool shouldRepaint(_HeartArt old) => old.lights != lights;
}

class _KeepsakeArt extends StatelessWidget {
  const _KeepsakeArt();
  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size.infinite, painter: _FaceArt());
}

// A child's drawing in a gold roundel.
class _FaceArt extends CustomPainter {
  const _FaceArt();
  @override
  void paint(Canvas c, Size size) {
    c.translate(size.width / 2, size.height * .53);
    c.scale(size.shortestSide * .42 / 50);
    drawCharm(c, const Charm(Kind.locket, .5, .5, 0xffb8323f), 50);
    c.drawCircle(Offset.zero, 35, fill(const Color(0xffdcebe2)));
    final line = pen(const Color(0xff1a2b2c), 3.4);
    c.drawCircle(const Offset(-10, -3), 8, line);
    c.drawCircle(const Offset(12, 2), 6, line);
    c.drawLine(const Offset(-10, 5), const Offset(-10, 24), line);
    c.drawLine(const Offset(12, 8), const Offset(12, 24), line);
    c.drawLine(const Offset(-10, 13), const Offset(12, 16), line);
    star(
      c,
      const Offset(2, -21),
      8,
      const Color(0xffe89b2c),
      tips: 5,
      inner: .45,
    );
  }

  @override
  bool shouldRepaint(_FaceArt old) => false;
}

class _WeatherArt extends CustomPainter {
  const _WeatherArt(this.weather);
  final Weather weather;
  @override
  void paint(Canvas c, Size size) {
    final r = math.Random(9);
    if (weather == Weather.clear) {
      c.drawCircle(size.center(Offset.zero), 11, fill(ivory));
      glow(c, size.center(Offset.zero), 34, ivory, .5);
      return;
    }
    if (weather == Weather.stars) {
      for (final (x, y) in const [(.34, .66), (.72, .5), (.52, .9)]) {
        final to = Offset(size.width * x, size.height * y);
        final from = to + const Offset(20, -23);
        c.drawLine(
          from,
          to,
          linear(from, to, [fade(white, 0), white])..strokeWidth = 2,
        );
        glow(c, to, 8, ivory, .9);
      }
    }
    for (int i = 0; i < 13; i++) {
      final p = Offset(
        r.nextDouble() * size.width,
        r.nextDouble() * size.height,
      );
      final s = 1.5 + r.nextDouble() * 3;
      switch (weather) {
        case Weather.snow:
          if (i % 4 == 0) {
            c.save();
            c.translate(p.dx, p.dy);
            flake(c, s * 2, white);
            c.restore();
          } else {
            c.drawCircle(p, s * .8, fill(fade(white, .86)));
          }
        case Weather.spark:
          glow(c, p, s * 4, gold, .7);
          c.drawCircle(p, s * .5, fill(ivory));
        case Weather.petals:
          c.save();
          c.translate(p.dx, p.dy);
          c.rotate(i * 1.3);
          c.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: s * 3.4,
              height: s * 1.7,
            ),
            fill(const Color(0xffffb7b9)),
          );
          c.restore();
        case Weather.bubbles:
          c.drawCircle(p, s * 1.7, pen(fade(const Color(0xffbff3f1), .9), 1.3));
        case Weather.stars:
          star(c, p, s, fade(white, .8), inner: .2);
        case Weather.clear:
          break;
      }
    }
  }

  @override
  bool shouldRepaint(_WeatherArt old) => old.weather != weather;
}

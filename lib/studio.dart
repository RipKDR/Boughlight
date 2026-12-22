import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'export.dart';
import 'maker.dart';
import 'moods.dart';
import 'ornaments.dart' show fade;
import 'scene.dart';
import 'shelves.dart';
import 'stage.dart';
import 'storage.dart';
import 'style.dart';
import 'trees.dart';

enum Mode {
  tree('Shape', 'Centrepiece', Glyph.tree),
  trim('Trim', 'Trimmings', Glyph.trim),
  light('Light', 'Light', Glyph.light),
  world('World', 'World', Glyph.world);

  const Mode(this.label, this.title, this.glyph);
  final String label, title;
  final Glyph glyph;
}

Route<T> glide<T>(BuildContext context, Widget page) => PageRouteBuilder<T>(
  transitionDuration: pace(context, 340),
  reverseTransitionDuration: pace(context, 240),
  pageBuilder: (_, _, _) => page,
  transitionsBuilder: (_, run, _, child) {
    final ease = CurvedAnimation(parent: run, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: ease,
      child: ScaleTransition(
        scale: Tween(begin: 1.025, end: 1.0).animate(ease),
        child: child,
      ),
    );
  },
);

class SaveBadge extends StatelessWidget {
  const SaveBadge(this.editor, {super.key});
  final Editor editor;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: editor.status,
    builder: (context, state, _) => Semantics(
      liveRegion: state == SaveState.failed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            switch (state) {
              SaveState.saved => Icons.check_circle_rounded,
              SaveState.saving => Icons.more_horiz_rounded,
              SaveState.failed => Icons.error_rounded,
            },
            size: 15,
            color: state == SaveState.failed
                ? const Color(0xffffa99f)
                : const Color(0xff9ed8b8),
          ),
          const SizedBox(width: 5),
          Text(switch (state) {
            SaveState.saved => 'Saved',
            SaveState.saving => 'Saving',
            SaveState.failed => 'Not saved',
          }, style: label.copyWith(fontSize: 12.5, color: chalk)),
        ],
      ),
    ),
  );
}

class Studio extends StatefulWidget {
  const Studio(this.editor, {super.key, this.hint = false});
  final Editor editor;
  // One line of help over the scene, shown to first-time decorators.
  final bool hint;
  @override
  State<Studio> createState() => _StudioState();
}

class _StudioState extends State<Studio> {
  Editor get editor => widget.editor;
  Scene get scene => editor.scene;
  final _scroll = ScrollController(keepScrollOffset: false);
  final _burst = GlobalKey<BurstState>();
  final _kit = TrimKit();
  Mode _mode = Mode.tree;
  int? _selected;
  bool _paused = false, _full = false, _tools = true, _portrait = false;
  bool _open = false, _drawer = true;
  late bool _hint = widget.hint;
  Timer? _fade;
  Size _stage = Size.zero;

  @override
  void dispose() {
    _fade?.cancel();
    _scroll.dispose();
    _kit.dispose();
    super.dispose();
  }

  void _top() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _pick(Mode m, {bool wide = false}) {
    setState(() {
      if (wide && _drawer && m == _mode && _selected == null) {
        _drawer = false;
      } else {
        _drawer = true;
      }
      _selected = null;
      _mode = m;
    });
    _top();
  }

  void _select(int? i) {
    if (_selected == i) return;
    setState(() {
      _selected = i;
      if (i != null) {
        _mode = Mode.trim;
        _hint = false;
      }
    });
    _top();
  }

  void _undo() {
    _select(null);
    editor.undo();
  }

  void _redo() {
    _select(null);
    editor.redo();
  }

  void _surprise() {
    _select(null);
    editor.start(keepingMine(remix(freshSeed()), scene));
    _burst.currentState?.fire();
  }

  void _shuffle() {
    _select(null);
    final seed = freshSeed();
    editor.apply(switch (_mode) {
      Mode.tree => shuffleTree(scene, seed),
      Mode.trim => shuffleTrim(scene, seed),
      Mode.light => shuffleLight(scene, seed),
      Mode.world => shuffleWorld(scene, seed),
    });
    _burst.currentState?.fire();
  }

  void _hang(Charm item, [Offset? at]) {
    try {
      final p = at ?? scene.nextSpot();
      final next = scene.add(item.copy(x: p.dx, y: p.dy));
      editor.apply(next);
      _select(next.charms.length - 1);
      if (!_stage.isEmpty) {
        _burst.currentState?.fire(
          TreeFrame(_stage, next).screen(next.charms.last),
        );
      }
    } on FormatException catch (e) {
      tell(context, e.message);
    }
  }

  String? _capacity(Charm charm, int? index) {
    try {
      if (index == null) {
        final p = scene.nextSpot();
        scene.add(charm.copy(x: p.dx, y: p.dy));
      } else if (scene.replace(index, charm).images.length > maxPictures) {
        return 'Eight unique pictures per scene. Remove a picture to make another.';
      }
      return null;
    } on FormatException catch (e) {
      return e.message;
    }
  }

  Future<void> _craft({int? index, Craft start = Craft.draw}) async {
    if (index == null && scene.charms.length >= maxCharms) {
      tell(context, 'Make room by removing an ornament.');
      return;
    }
    final result = await showDialog<Charm>(
      context: context,
      barrierColor: fade(night, .72),
      builder: (_) => Maker(
        previous: index == null ? null : scene.charms[index],
        start: start,
        color: _kit.color,
        validate: (charm) => _capacity(charm, index),
      ),
    );
    if (!mounted || result == null) return;
    if (index == null) {
      _hang(result);
    } else {
      editor.apply(scene.replace(index, result));
    }
  }

  void _customise(int index) => _craft(index: index, start: Craft.paint);

  void _move(int i, Offset p) {
    if (i >= scene.charms.length) return;
    editor.preview(scene.replace(i, scene.charms[i].copy(x: p.dx, y: p.dy)));
  }

  void _shape(int i, double scale, double angle) {
    if (i >= scene.charms.length) return;
    editor.preview(
      scene.replace(i, scene.charms[i].copy(scale: scale, angle: angle)),
    );
  }

  void _nudge(double dx, double dy) {
    final i = _selected;
    if (i == null) return;
    final c = scene.charms[i];
    editor.apply(scene.replace(i, c.copy(x: c.x + dx, y: c.y + dy)));
  }

  void _delete() {
    final i = _selected;
    if (i == null) return;
    _select(null);
    editor.apply(scene.remove(i));
  }

  void _finish() {
    editor.end();
    _select(null);
    Navigator.push(context, glide(context, FinishPage(editor)));
  }

  void _reveal() {
    if (!_full) return;
    if (!_tools) setState(() => _tools = true);
    _fade?.cancel();
    if (!MediaQuery.accessibleNavigationOf(context)) {
      _fade = Timer(const Duration(seconds: 3), () {
        if (mounted && _full) setState(() => _tools = false);
      });
    }
  }

  void _toggleFull() {
    _fade?.cancel();
    setState(() {
      _full = !_full;
      _tools = true;
    });
    if (_full) _reveal();
  }

  void _togglePause() {
    setState(() => _paused = !_paused);
    _reveal();
  }

  void _back() {
    if (_full) {
      _toggleFull();
    } else if (_selected != null) {
      _select(null);
    } else if (_open) {
      setState(() => _open = false);
    } else {
      Navigator.maybePop(context);
    }
  }

  // ---------------------------------------------------------------- Canvas

  Widget _scene() => LayoutBuilder(
    builder: (context, box) {
      _stage = box.biggest;
      return DragTarget<Charm>(
        onAcceptWithDetails: (d) {
          final local = (context.findRenderObject()! as RenderBox)
              .globalToLocal(d.offset);
          _hang(d.data, TreeFrame(box.biggest, scene).fraction(local));
        },
        builder: (context, over, _) => Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: pace(context, 460),
              switchInCurve: Curves.easeOut,
              layoutBuilder: (current, old) => Stack(
                fit: StackFit.expand,
                children: [
                  for (final w in old) IgnorePointer(child: w),
                  ?current,
                ],
              ),
              child: Stage(
                scene,
                key: ValueKey((editor.chapter, scene.tree, scene.sky)),
                selection: _full ? null : _selected,
                paused: _paused,
                onSelect: _full ? null : _select,
                onMove: _move,
                onMoveEnd: editor.end,
                onMoveCancel: editor.cancel,
                onShape: _shape,
              ),
            ),
            if (over.isNotEmpty)
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: amber, width: 3),
                  ),
                ),
              ),
            Burst(key: _burst),
          ],
        ),
      );
    },
  );

  Widget _canvas() => Stack(
    fit: StackFit.expand,
    children: [
      if (_portrait && !_full)
        ColoredBox(
          color: nightHi,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: AspectRatio(
                aspectRatio: 1440 / 3120,
                child: ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(26)),
                  child: _scene(),
                ),
              ),
            ),
          ),
        )
      else
        _scene(),
      if (_full)
        MouseRegion(
          onHover: (_) => _reveal(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (_tools) {
                _fade?.cancel();
                setState(() => _tools = false);
              } else {
                _reveal();
              }
            },
            onDoubleTap: _toggleFull,
          ),
        ),
    ],
  );

  Widget _view(BuildContext context) {
    final quiet = still(context) || !scene.moves;
    return Floating(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!_full)
            IconButton(
              tooltip: _portrait ? 'Fill workspace' : 'Preview tall phone',
              isSelected: _portrait,
              icon: Icon(
                _portrait
                    ? Icons.fit_screen_outlined
                    : Icons.phone_iphone_rounded,
              ),
              onPressed: () => setState(() => _portrait = !_portrait),
            ),
          if (!quiet)
            IconButton(
              tooltip: _paused ? 'Resume preview' : 'Pause preview',
              icon: Icon(
                _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              ),
              onPressed: _togglePause,
            ),
          IconButton(
            tooltip: _full ? 'Exit preview' : 'Full-screen preview',
            icon: Icon(
              _full ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
            ),
            onPressed: _toggleFull,
          ),
        ],
      ),
    );
  }

  Widget _history() => Floating(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Undo',
          icon: const Icon(Icons.undo_rounded),
          onPressed: editor.canUndo ? _undo : null,
        ),
        IconButton(
          tooltip: 'Redo',
          icon: const Icon(Icons.redo_rounded),
          onPressed: editor.canRedo ? _redo : null,
        ),
      ],
    ),
  );

  Widget _hintSlip() => Material(
    color: paperHi,
    elevation: 6,
    shadowColor: Colors.black54,
    shape: const StadiumBorder(),
    child: Padding(
      padding: const EdgeInsets.only(left: 18),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              'Select an ornament to change it. Drag to move it.',
              style: label.copyWith(fontSize: 13.5),
            ),
          ),
          IconButton(
            tooltip: 'Dismiss tip',
            onPressed: () => setState(() => _hint = false),
            icon: const Icon(Icons.close_rounded, size: 19),
          ),
        ],
      ),
    ),
  );

  // ---------------------------------------------------------------- Panels

  Widget _panel({required bool compact}) {
    final i = _selected;
    if (i != null && i < scene.charms.length) {
      return Inspector(
        editor,
        i,
        select: _select,
        hang: _hang,
        customise: _customise,
        compact: compact,
      );
    }
    return switch (_mode) {
      Mode.tree => TreePanel(editor, compact: compact),
      Mode.trim => ListenableBuilder(
        listenable: _kit,
        builder: (_, _) => TrimPanel(
          editor,
          _kit,
          hang: _hang,
          paint: () => _craft(start: Craft.paint),
          craft: _craft,
          select: _select,
          compact: compact,
        ),
      ),
      Mode.light => LightPanel(editor, compact: compact),
      Mode.world => WorldPanel(editor, compact: compact),
    };
  }

  Widget _heading({required bool compact}) {
    final i = _selected;
    if (i != null && i < scene.charms.length) {
      final c = scene.charms[i];
      return Row(
        children: [
          if (compact)
            SizedBox.square(dimension: 38, child: CharmArt(c))
          else
            IconButton(
              tooltip: 'Back to trimmings',
              onPressed: () => _select(null),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              c.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: display(compact ? 18 : 24),
            ),
          ),
          if (compact && (c.kind.blown || c.kind == Kind.locket))
            IconButton(
              tooltip: 'Customise ornament',
              onPressed: () => _customise(i),
              icon: const Icon(Icons.brush_outlined),
            ),
          IconButton(
            tooltip: 'Duplicate ornament',
            onPressed: () => _hang(c),
            icon: const Icon(Icons.copy_rounded, size: 20),
          ),
          IconButton(
            tooltip: 'Remove ornament',
            onPressed: _delete,
            icon: const Icon(Icons.delete_outline_rounded, color: berry),
          ),
          if (compact)
            IconButton(
              tooltip: 'Done editing',
              onPressed: () => _select(null),
              style: IconButton.styleFrom(
                backgroundColor: pine,
                foregroundColor: chalk,
              ),
              icon: const Icon(Icons.check_rounded),
            ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: compact && !_open && _mode == Mode.trim
              ? ListenableBuilder(
                  listenable: _kit,
                  builder: (_, _) => FamilyTabs(_kit),
                )
              : Text(
                  _mode.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: display(compact ? 21 : 29),
                ),
        ),
        IconButton(
          tooltip: 'Shuffle ${_mode.label.toLowerCase()} only',
          onPressed: _shuffle,
          icon: const Icon(Icons.shuffle_rounded),
        ),
        if (compact)
          TextButton(
            onPressed: () {
              setState(() => _open = !_open);
              _top();
            },
            child: Row(
              children: [
                Text(_open ? 'Show less' : 'Show all'),
                Icon(
                  _open
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.keyboard_arrow_up_rounded,
                  size: 20,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _saveTrouble() => Material(
    color: berry,
    child: Padding(
      padding: const EdgeInsets.only(left: 16),
      child: Row(
        children: [
          Expanded(
            child: Text(
              editor.saveMessage,
              style: label.copyWith(color: chalk),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: chalk),
            onPressed: editor.flush,
            child: const Text('Retry'),
          ),
        ],
      ),
    ),
  );

  // --------------------------------------------------------------- Desktop

  Widget _rail(BoxConstraints box) {
    final short = box.maxHeight < 560;
    return Material(
      color: night,
      child: SizedBox(
        width: short ? 68 : 86,
        child: LayoutBuilder(
          builder: (context, inner) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: inner.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    children: [
                      SizedBox(height: short ? 4 : 16),
                      IconButton(
                        tooltip: 'Home',
                        style: artIcon,
                        onPressed: () => Navigator.maybePop(context),
                        icon: const CustomPaint(
                          size: Size.square(38),
                          painter: BoughMark(ink: Color(0xff8fdcc0)),
                        ),
                      ),
                      SizedBox(height: short ? 0 : 20),
                      for (final m in Mode.values)
                        _RailItem(
                          m.label,
                          m.glyph,
                          selected: _mode == m && _drawer,
                          short: short,
                          onTap: () => _pick(m, wide: true),
                        ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: short ? 2 : 14,
                      top: short ? 0 : 12,
                    ),
                    child: _RailItem(
                      'Finish',
                      Glyph.finish,
                      selected: false,
                      short: short,
                      onTap: _finish,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _wide(BuildContext context, BoxConstraints box) {
    final short = box.maxHeight < 560;
    final drawer = math.min(364.0, box.maxWidth * .4);
    final canvas = box.maxWidth - (short ? 68 : 86) - (_drawer ? drawer : 0);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final roomy = canvas > 860 * scale;
    final edge = short ? 10.0 : 20.0;
    return Row(
      children: [
        _rail(box),
        if (_drawer)
          SizedBox(
            width: drawer,
            child: Material(
              color: paper,
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(22, short ? 4 : 22, 12, 4),
                    child: _heading(compact: false),
                  ),
                  Expanded(
                    child: Scrollbar(
                      controller: _scroll,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(22, 10, 22, 30),
                        child: _panel(compact: false),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _canvas(),
              Positioned(
                top: edge,
                left: edge,
                right: edge,
                child: Row(
                  children: [
                    if (roomy)
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Floating(
                            child: InkWell(
                              onTap: () => keepScene(context, editor),
                              child: Tooltip(
                                message: 'Keep a copy on your shelf',
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    18,
                                    11,
                                    16,
                                    11,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          scene.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: display(18, color: chalk),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      SaveBadge(editor),
                                      const SizedBox(width: 10),
                                      const Icon(
                                        Icons.bookmark_add_outlined,
                                        size: 20,
                                        color: chalk,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      Floating(
                        child: IconButton(
                          tooltip: 'Keep a copy',
                          onPressed: () => keepScene(context, editor),
                          icon: const Icon(Icons.bookmark_add_outlined),
                        ),
                      ),
                    if (roomy) const SizedBox(width: 14) else const Spacer(),
                    _history(),
                    const SizedBox(width: 10),
                    if (roomy) ...[
                      OutlinedButton.icon(
                        style: ghostButton,
                        onPressed: _surprise,
                        icon: const GlyphIcon(Glyph.dice, color: chalk),
                        label: const Text('Surprise me'),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.icon(
                        style: litButton,
                        onPressed: _finish,
                        icon: const Icon(Icons.wallpaper_rounded, size: 20),
                        label: const Text('Use wallpaper'),
                      ),
                    ] else ...[
                      Floating(
                        child: IconButton(
                          tooltip: 'Surprise me',
                          onPressed: _surprise,
                          icon: const GlyphIcon(Glyph.dice, color: chalk),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: 'Use wallpaper',
                        child: FilledButton(
                          style: litButton,
                          onPressed: _finish,
                          child: const Text('Use'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Positioned(right: edge, bottom: edge, child: _view(context)),
              if (!roomy && !short)
                Positioned(
                  left: edge,
                  bottom: edge,
                  child: Floating(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: SaveBadge(editor),
                    ),
                  ),
                ),
              if (_hint && roomy)
                Positioned(bottom: edge + 4, left: edge, child: _hintSlip()),
            ],
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------------- Phone

  Widget _narrow(BuildContext context, BoxConstraints box) {
    final inset = MediaQuery.paddingOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    final heading = math.max(50.0, 30 * scale);
    final strip = 92 + 17 * scale;
    const dock = 66.0;
    final peek = 14 + heading + strip + dock + inset.bottom;
    final full = math.max(peek, math.min(box.maxHeight * .6, 600.0));
    final tray = _open ? full : peek;
    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: night)),
        Positioned(
          // With the tray up, the buttons would sit on the topper.
          top: _open ? inset.top + 62 : 0,
          left: 0,
          right: 0,
          // The scene resizes once. Only the tray glides.
          bottom: tray - 24,
          child: _canvas(),
        ),
        Positioned(
          top: inset.top + 8,
          left: 10,
          right: 10,
          child: Row(
            children: [
              Floating(
                child: IconButton(
                  tooltip: 'Home',
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.home_outlined),
                ),
              ),
              const Spacer(),
              _history(),
              const SizedBox(width: 6),
              Floating(
                child: IconButton(
                  tooltip: 'Surprise me',
                  onPressed: _surprise,
                  icon: const GlyphIcon(Glyph.dice, color: chalk),
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: 'Use wallpaper',
                child: FilledButton(
                  style: litButton.copyWith(
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 16),
                    ),
                  ),
                  onPressed: _finish,
                  child: const Text('Use'),
                ),
              ),
            ],
          ),
        ),
        if (!_open || box.maxHeight - full > 250)
          Positioned(
            left: 10,
            right: 10,
            bottom: tray + 8,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (_hint)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _hintSlip(),
                    ),
                  )
                else ...[
                  Floating(
                    child: InkWell(
                      onTap: () => keepScene(context, editor),
                      child: Tooltip(
                        message: 'Keep a copy',
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: SaveBadge(editor),
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                ],
                if (!_hint || box.maxWidth > 560) _view(context),
              ],
            ),
          ),
        AnimatedPositioned(
          duration: pace(context, 230),
          curve: Curves.easeOutCubic,
          left: 0,
          right: 0,
          bottom: 0,
          height: tray,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 22,
                  offset: Offset(0, -4),
                ),
              ],
            ),
            child: Material(
              color: paper,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onVerticalDragEnd: (d) {
                      final v = d.primaryVelocity ?? 0;
                      if (v.abs() > 60) setState(() => _open = v < 0);
                    },
                    child: Column(
                      children: [
                        Container(
                          width: 36,
                          height: 4,
                          margin: const EdgeInsets.only(top: 7, bottom: 3),
                          decoration: const BoxDecoration(
                            color: crease,
                            borderRadius: pill,
                          ),
                        ),
                        SizedBox(
                          height: heading,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 16, right: 6),
                            child: _heading(compact: true),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _open
                        ? Scrollbar(
                            controller: _scroll,
                            child: SingleChildScrollView(
                              controller: _scroll,
                              padding: const EdgeInsets.fromLTRB(16, 6, 16, 26),
                              child: _panel(compact: false),
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: KeyedSubtree(
                              key: ValueKey(_mode),
                              child: _panel(compact: true),
                            ),
                          ),
                  ),
                  Container(
                    height: dock + inset.bottom,
                    padding: EdgeInsets.only(bottom: inset.bottom),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: crease)),
                    ),
                    child: Row(
                      children: [
                        for (final m in Mode.values)
                          Expanded(
                            child: _DockItem(
                              m.label,
                              m.glyph,
                              selected: _mode == m,
                              onTap: () => _pick(m),
                            ),
                          ),
                        Expanded(
                          child: _DockItem(
                            'Finish',
                            Glyph.finish,
                            selected: false,
                            onTap: _finish,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _layout(BuildContext context, BoxConstraints box) {
    if (box.maxWidth < 240 || box.maxHeight < 240) return const TooSmall();
    if (_full) {
      return Stack(
        fit: StackFit.expand,
        children: [
          _canvas(),
          if (_tools)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 14,
              right: 14,
              child: _view(context),
            ),
        ],
      );
    }
    final wide =
        box.maxWidth >= 780 && box.maxWidth > box.maxHeight * .9 ||
        box.maxWidth >= 570 && box.maxHeight < 490;
    final body = wide ? _wide(context, box) : _narrow(context, box);
    if (!editor.saveFailed) return body;
    return Column(
      children: [
        SafeArea(bottom: false, child: _saveTrouble()),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: LayoutBuilder(
              builder: (context, rest) =>
                  wide ? _wide(context, rest) : _narrow(context, rest),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: editor,
    builder: (context, child) {
      if (_selected != null && _selected! >= scene.charms.length) {
        _selected = null;
      }
      return PopScope(
        canPop: !_full && _selected == null && !_open,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): _back,
            if (!_full) ...{
              const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
                  _undo,
              const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _undo,
              const SingleActivator(LogicalKeyboardKey.keyY, control: true):
                  _redo,
              const SingleActivator(
                LogicalKeyboardKey.keyZ,
                control: true,
                shift: true,
              ): _redo,
              const SingleActivator(
                LogicalKeyboardKey.keyZ,
                meta: true,
                shift: true,
              ): _redo,
              const SingleActivator(
                LogicalKeyboardKey.keyS,
                control: true,
              ): () =>
                  keepScene(context, editor),
              for (final (i, key) in const [
                LogicalKeyboardKey.digit1,
                LogicalKeyboardKey.digit2,
                LogicalKeyboardKey.digit3,
                LogicalKeyboardKey.digit4,
              ].indexed)
                SingleActivator(key): () => _pick(Mode.values[i]),
              if (_selected != null) ...{
                const SingleActivator(LogicalKeyboardKey.delete): _delete,
                const SingleActivator(LogicalKeyboardKey.backspace): _delete,
                const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                    _nudge(-.01, 0),
                const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                    _nudge(.01, 0),
                const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                    _nudge(0, -.01),
                const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                    _nudge(0, .01),
              },
            },
          },
          child: Focus(
            autofocus: true,
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              body: LayoutBuilder(builder: _layout),
            ),
          ),
        ),
      );
    },
  );
}

class TooSmall extends StatelessWidget {
  const TooSmall({super.key});
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: night,
    child: Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('Boughlight', style: display(22, color: chalk)),
      ),
    ),
  );
}

class _RailItem extends StatelessWidget {
  const _RailItem(
    this.name,
    this.glyph, {
    required this.selected,
    required this.onTap,
    required this.short,
  });
  final String name;
  final Glyph glyph;
  final bool selected, short;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: InkWell(
      onTap: onTap,
      focusColor: fade(amber, .3),
      hoverColor: fade(chalk, .07),
      child: SizedBox(
        height: short ? 58 : 76,
        width: double.infinity,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // The chosen mode reads as a tab cut from the paper beside it.
            Positioned.fill(
              left: selected ? 9 : 60,
              child: AnimatedOpacity(
                opacity: selected ? 1 : 0,
                duration: pace(context, 150),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: paper,
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(16),
                    ),
                  ),
                ),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GlyphIcon(
                  glyph,
                  size: short ? 24 : 30,
                  color: selected ? pine : chalk,
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 18,
                  child: FittedBox(
                    child: Text(
                      name,
                      style: label.copyWith(
                        fontSize: 13,
                        color: selected ? textColor : chalk,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _DockItem extends StatelessWidget {
  const _DockItem(
    this.name,
    this.glyph, {
    required this.selected,
    required this.onTap,
  });
  final String name;
  final Glyph glyph;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: pace(context, 170),
            width: 50,
            height: 31,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? pine : Colors.transparent,
              borderRadius: pill,
            ),
            child: GlyphIcon(
              glyph,
              size: 23,
              color: selected ? chalk : textColor,
            ),
          ),
          const SizedBox(height: 3),
          SizedBox(
            height: 17,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                name,
                style: label.copyWith(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

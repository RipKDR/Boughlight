import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'art.dart';
import 'landscape.dart';
import 'ornaments.dart';
import 'pictures.dart';
import 'scene.dart';
import 'trees.dart';

class Stage extends StatefulWidget {
  const Stage(
    this.scene, {
    super.key,
    this.selection,
    this.paused = false,
    this.wallpaper = false,
    this.onSelect,
    this.onMove,
    this.onMoveEnd,
    this.onMoveCancel,
    this.onShape,
    this.drift,
  });
  final Scene scene;
  final int? selection;
  final bool paused, wallpaper;
  final ValueChanged<int?>? onSelect;
  final void Function(int, Offset)? onMove;
  final VoidCallback? onMoveEnd, onMoveCancel;
  // Size and turn, from the handle on the selection ring.
  final void Function(int, double scale, double angle)? onShape;
  // Pointer or scroll parallax from -1 to 1. Moves finished layers only.
  final ValueListenable<Offset>? drift;
  @override
  State<Stage> createState() => _StageState();
}

class _StageState extends State<Stage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final clock = ValueNotifier<double>(0);
  late final Ticker _ticker;
  double _offset = 0;
  int _generation = 0;
  bool _active = true, _reduce = false;
  Map<String, ui.Image> _images = {};
  int? _drag;
  bool _shaping = false;
  double _turn = 0, _reach = 1;
  Offset _delta = Offset.zero;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final current = WidgetsBinding.instance.lifecycleState;
    _active =
        current == null ||
        current == AppLifecycleState.resumed ||
        current == AppLifecycleState.inactive;
    _ticker = createTicker((elapsed) {
      final next = _offset + elapsed.inMicroseconds / 1e6;
      if (next - clock.value >= 1 / (widget.wallpaper ? 24 : 40)) {
        clock.value = next;
      }
    });
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    _sync();
  }

  @override
  void didUpdateWidget(Stage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!setEquals(oldWidget.scene.images, widget.scene.images)) _load();
    _sync();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    if (widget.scene.images.isEmpty && _images.isEmpty) return;
    try {
      final next = await loadPictures(widget.scene);
      if (!mounted || generation != _generation) {
        disposePictures(next);
        return;
      }
      final old = _images;
      setState(() => _images = next);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        disposePictures(old);
      });
    } catch (e) {
      if (kDebugMode) debugPrint('Locket could not be displayed: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active =
        state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
    _sync();
  }

  void _sync() {
    final s = widget.scene;
    final animate = _active && !widget.paused && !_reduce && s.moves;
    if (animate && !_ticker.isActive) {
      _offset = clock.value;
      _ticker.start();
    }
    if (!animate && _ticker.isActive) _ticker.stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    clock.dispose();
    disposePictures(_images);
    super.dispose();
  }

  // The sky slides less than the centrepiece, which gives the scene depth.
  Widget _layer(double depth, CustomPaint art) {
    final layer = RepaintBoundary(child: art);
    final drift = widget.drift;
    if (drift == null) return layer;
    return AnimatedBuilder(
      animation: drift,
      child: layer,
      builder: (context, child) => Transform.translate(
        offset: _reduce ? Offset.zero : drift.value * depth,
        child: Transform.scale(scale: depth < 0 ? 1.03 : 1, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.scene;
    final painted = ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          _layer(-7, CustomPaint(painter: _Sky(s), isComplex: true)),
          _layer(9, CustomPaint(painter: _Tree(s), isComplex: true)),
          _layer(9, CustomPaint(painter: _Decor(s, _images), isComplex: true)),
          _layer(9, CustomPaint(painter: _Motion(s, clock), willChange: true)),
          if (widget.selection != null && widget.selection! < s.charms.length)
            CustomPaint(painter: _Ring(s, widget.selection!)),
        ],
      ),
    );
    if (widget.onSelect == null) return painted;
    return LayoutBuilder(
      builder: (context, constraints) {
        final frame = TreeFrame(constraints.biggest, s);
        int? hit(Offset p) => frame.hit(s.charms, p);
        return Semantics(
          label:
              '${s.name}. ${s.tree.label}, ${s.charms.length} ornaments. Select an ornament or choose one from the layer list.',
          image: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => widget.onSelect!(hit(d.localPosition)),
            onPanDown: (d) {
              final chosen = widget.selection;
              _shaping = false;
              if (chosen != null &&
                  chosen < s.charms.length &&
                  widget.onShape != null) {
                final c = s.charms[chosen];
                final handle = ringHandle(frame, c);
                if ((handle - d.localPosition).distance < 22) {
                  final arm = d.localPosition - frame.screen(c);
                  _drag = chosen;
                  _shaping = true;
                  _turn = c.angle - arm.direction;
                  _reach = c.scale / math.max(1, arm.distance);
                  return;
                }
              }
              _drag = hit(d.localPosition);
              if (_drag != null) {
                _delta = frame.screen(s.charms[_drag!]) - d.localPosition;
              }
            },
            onPanStart: (_) {
              if (_drag != null) widget.onSelect!(_drag);
            },
            onPanUpdate: (d) {
              if (_drag != null && _shaping) {
                final arm = d.localPosition - frame.screen(s.charms[_drag!]);
                var angle = arm.direction + _turn;
                if (angle > math.pi) angle -= math.pi * 2;
                if (angle < -math.pi) angle += math.pi * 2;
                // Upright is a friendly place to land.
                if (angle.abs() < .06) angle = 0;
                widget.onShape!(_drag!, arm.distance * _reach, angle);
              } else if (_drag != null) {
                widget.onMove?.call(
                  _drag!,
                  frame.fraction(d.localPosition + _delta),
                );
              }
            },
            onPanEnd: (_) {
              if (_drag != null) widget.onMoveEnd?.call();
              _drag = null;
            },
            onPanCancel: () {
              if (_drag != null) widget.onMoveCancel?.call();
              _drag = null;
            },
            child: painted,
          ),
        );
      },
    );
  }
}

bool _sameShape(Scene a, Scene b) =>
    a.tree == b.tree &&
    a.foliage == b.foliage &&
    a.garland == b.garland &&
    a.lights == b.lights &&
    a.topper == b.topper &&
    a.glow == b.glow &&
    a.height == b.height &&
    a.shift == b.shift &&
    a.seed == b.seed;

class _Sky extends CustomPainter {
  _Sky(this.scene);
  final Scene scene;
  @override
  void paint(Canvas c, Size size) => landscape(c, size, scene);
  @override
  bool shouldRepaint(_Sky old) =>
      scene.sky != old.scene.sky || scene.seed != old.scene.seed;
}

class _Tree extends CustomPainter {
  _Tree(this.scene);
  final Scene scene;
  @override
  void paint(Canvas c, Size size) => treeLayer(c, size, scene);
  @override
  bool shouldRepaint(_Tree old) => !_sameShape(scene, old.scene);
}

class _Decor extends CustomPainter {
  _Decor(this.scene, this.images);
  final Scene scene;
  final Map<String, ui.Image> images;
  @override
  void paint(Canvas c, Size size) => keepsakes(c, size, scene, images);
  @override
  bool shouldRepaint(_Decor old) =>
      old.scene.tree != scene.tree ||
      old.scene.charms != scene.charms ||
      old.images != images ||
      old.scene.height != scene.height ||
      old.scene.shift != scene.shift;
}

class _Motion extends CustomPainter {
  _Motion(this.scene, this.clock) : super(repaint: clock);
  final Scene scene;
  final ValueNotifier<double> clock;
  @override
  void paint(Canvas c, Size size) => atmosphere(c, size, scene, clock.value);
  @override
  bool shouldRepaint(_Motion old) => scene != old.scene;
}

// Up and to the right of the ornament, clear of the finger that dragged it.
Offset ringHandle(TreeFrame frame, Charm item) =>
    frame.screen(item) +
    Offset.fromDirection(
      -math.pi / 4,
      math.max(24.0, TreeFrame.radius(item) * frame.scale + 11),
    );

class _Ring extends CustomPainter {
  _Ring(this.scene, this.index);
  final Scene scene;
  final int index;
  @override
  void paint(Canvas c, Size size) {
    final frame = TreeFrame(size, scene);
    final item = scene.charms[index];
    final p = frame.screen(item);
    final handle = ringHandle(frame, item);
    final r = (handle - p).distance;
    c.drawCircle(p, r, pen(fade(ink, .55), 5));
    c.drawCircle(p, r, pen(gold, 2));
    c.drawCircle(handle, 9, fill(fade(ink, .6)));
    c.drawCircle(handle, 7.5, fill(gold));
    c.drawArc(
      Rect.fromCircle(center: handle, radius: 3.4),
      -2.4,
      4,
      false,
      pen(ink, 1.6),
    );
  }

  @override
  bool shouldRepaint(_Ring old) => scene != old.scene || index != old.index;
}

class Miniature extends CustomPainter {
  const Miniature(this.scene, {this.treeOnly = false, this.skyOnly = false});
  final Scene scene;
  final bool treeOnly, skyOnly;
  @override
  void paint(Canvas c, Size size) {
    if (!size.width.isFinite ||
        !size.height.isFinite ||
        size.width <= 0 ||
        size.height <= 0) {
      return;
    }
    c.save();
    c.clipRect(Offset.zero & size);
    if (treeOnly) {
      TreeFrame(size, scene).enter(c);
      drawTree(c, scene);
      drawWire(c, scene);
      drawTop(c, scene.topper, Color(scene.lights.colors.first), scene.tree);
    } else if (skyOnly) {
      _sky(c, size);
    } else {
      paintScene(c, size, scene, const {});
    }
    c.restore();
  }

  void _sky(Canvas c, Size size) => landscape(c, size, scene);
  @override
  bool shouldRepaint(Miniature old) =>
      old.scene != scene || old.treeOnly != treeOnly || old.skyOnly != skyOnly;
}

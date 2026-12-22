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
  });
  final Scene scene;
  final int? selection;
  final bool paused, wallpaper;
  final ValueChanged<int?>? onSelect;
  final void Function(int, Offset)? onMove;
  final VoidCallback? onMoveEnd, onMoveCancel;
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

  @override
  Widget build(BuildContext context) {
    final s = widget.scene;
    final painted = ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(painter: _Base(s), isComplex: true),
          ),
          RepaintBoundary(
            child: CustomPaint(painter: _Decor(s, _images), isComplex: true),
          ),
          RepaintBoundary(
            child: CustomPaint(painter: _Motion(s, clock), willChange: true),
          ),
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
              '${s.name}. ${s.tree.label}, ${s.charms.length} ornaments. Tap an ornament or choose one from the layer list.',
          image: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => widget.onSelect!(hit(d.localPosition)),
            onPanDown: (d) {
              _drag = hit(d.localPosition);
              if (_drag != null) {
                _delta = frame.screen(s.charms[_drag!]) - d.localPosition;
              }
            },
            onPanStart: (_) {
              if (_drag != null) widget.onSelect!(_drag);
            },
            onPanUpdate: (d) {
              if (_drag != null) {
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
    a.sky == b.sky &&
    a.foliage == b.foliage &&
    a.garland == b.garland &&
    a.lights == b.lights &&
    a.topper == b.topper &&
    a.glow == b.glow &&
    a.height == b.height &&
    a.shift == b.shift &&
    a.seed == b.seed;

class _Base extends CustomPainter {
  _Base(this.scene);
  final Scene scene;
  @override
  void paint(Canvas c, Size size) => baseLayer(c, size, scene);
  @override
  bool shouldRepaint(_Base old) => !_sameShape(scene, old.scene);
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

class _Ring extends CustomPainter {
  _Ring(this.scene, this.index);
  final Scene scene;
  final int index;
  @override
  void paint(Canvas c, Size size) {
    final frame = TreeFrame(size, scene);
    final item = scene.charms[index];
    final p = frame.screen(item);
    final r = TreeFrame.radius(item) * frame.scale + 9;
    c.drawCircle(p, r, pen(fade(ink, .58), 4));
    c.drawCircle(p, r, pen(ivory, 1.7));
    c.drawCircle(p + Offset(r, 0), 3.4, fill(ivory));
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
      drawTop(c, scene.topper, Color(scene.lights.colors.first));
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

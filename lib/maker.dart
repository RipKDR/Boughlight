import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import 'ornaments.dart';
import 'pictures.dart';
import 'scene.dart';
import 'shelves.dart';
import 'style.dart';

enum Craft {
  paint('Paint'),
  draw('Draw'),
  photo('Photo');

  const Craft(this.label);
  final String label;
}

// The ornament bench. The piece hangs in front of you the whole time; tools
// sit on paper beside it.
class Maker extends StatefulWidget {
  const Maker({
    super.key,
    this.previous,
    this.validate,
    this.start = Craft.draw,
    this.color = 0xffb8323f,
  });
  final Charm? previous;
  final Craft start;
  final int color;
  // Runs before Navigator.pop so a full tree never discards freshly drawn art.
  final String? Function(Charm)? validate;
  @override
  State<Maker> createState() => _MakerState();
}

enum _Fold {
  free('Free', 1),
  mirror('Mirror', 2),
  flake('Snowflake', 6);

  const _Fold(this.label, this.arms);
  final String label;
  final int arms;
}

class _Mark {
  _Mark(this.color, this.width, this.fold, Offset first) : points = [first];
  final Color color;
  final double width;
  final _Fold fold;
  final List<Offset> points;
}

const _shapes = [
  Kind.globe,
  Kind.onion,
  Kind.tear,
  Kind.gem,
  Kind.heart,
  Kind.bell,
  Kind.acorn,
  Kind.drop,
  Kind.locket,
];
String _shapeName(Kind k) => switch (k) {
  Kind.globe => 'Round',
  Kind.onion => 'Onion',
  Kind.gem => 'Faceted',
  Kind.locket => 'Roundel',
  _ => k.label,
};

class _MakerState extends State<Maker> with SingleTickerProviderStateMixin {
  late final _name = TextEditingController(text: widget.previous?.text ?? '');
  late Craft _mode = widget.previous?.image.isNotEmpty ?? false
      ? Craft.draw
      : widget.start;
  late int _glass = widget.previous?.color ?? widget.color;
  late int _accent = widget.previous?.accent ?? cream;
  late Kind _kind = widget.previous?.kind ?? Kind.globe;
  late Pattern _pattern = widget.previous?.pattern ?? Pattern.nordic;
  late final _swing = AnimationController.unbounded(vsync: this);

  int _ink = cream;
  double _width = 9, _zoom = 1;
  _Fold _fold = _Fold.free;
  Offset _offset = Offset.zero;
  final _strokes = <_Mark>[];
  final _removed = <_Mark>[];
  ui.Image? _photo;
  bool _busy = false;
  int? _pointer;
  Offset _lastPoint = Offset.zero;
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    _swing.dispose();
    _photo?.dispose();
    super.dispose();
  }

  bool get _ready => switch (_mode) {
    Craft.paint => isValidText(_name.text.trim(), 24),
    Craft.draw => _strokes.isNotEmpty,
    Craft.photo => _photo != null,
  };
  Charm get _painted => Charm(
    _kind,
    .5,
    .5,
    _glass,
    text: _name.text.trim(),
    accent: _accent,
    pattern: _kind.blown ? _pattern : Pattern.plain,
  );

  void _nudge([double force = 2.6]) {
    if (still(context)) return;
    _swing.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 46, damping: 1.7),
        _swing.value,
        0,
        force,
      ),
    );
  }

  void _change(VoidCallback edit) {
    setState(edit);
    _nudge(1.4);
  }

  void _roll() {
    final r = math.Random();
    T pick<T>(List<T> from) => from[r.nextInt(from.length)];
    _change(() {
      _kind = pick(_shapes.sublist(0, 7));
      _pattern = pick(Pattern.values.sublist(1));
      _glass = pick(swatches);
      _accent = pick([cream, cream, ...swatches.where((v) => v != _glass)]);
    });
  }

  Future<void> _pick() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final next = await choosePhoto();
      if (!mounted) {
        next?.dispose();
        return;
      }
      if (next != null) {
        _photo?.dispose();
        _photo = next;
        _zoom = 1;
        _offset = Offset.zero;
      }
    } catch (e) {
      _error = e is FormatException
          ? e.message
          : 'Could not open the picture. Try a JPEG or PNG.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _hang() async {
    if (!_ready || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final paint = _mode == Craft.paint;
    final made = paint
        ? _painted
        : Charm(
            Kind.locket,
            .5,
            .5,
            _glass,
            image: widget.previous?.image ?? '',
          );
    final spot = widget.previous;
    final base = made.copy(
      x: spot?.x,
      y: spot?.y,
      angle: spot?.angle,
      scale: spot?.scale ?? 1.46,
    );
    // New art needs another picture slot. Check before the expensive canvas encode.
    if (!paint && widget.previous == null) {
      final blocked = widget.validate?.call(base.copy(image: 'pending-canvas'));
      if (blocked != null) {
        setState(() {
          _busy = false;
          _error = blocked;
        });
        return;
      }
    }
    try {
      var image = '';
      if (!paint) {
        final raster = await rasterize(
          portraitSize,
          portraitSize,
          (c) => _painter.paint(c, Size.square(portraitSize.toDouble())),
        );
        try {
          image = base64Encode(await bytesFor(raster));
        } finally {
          raster.dispose();
        }
      }
      if (!mounted) return;
      final charm = base.copy(image: image);
      final problem = widget.validate?.call(charm);
      if (problem != null) {
        setState(() {
          _busy = false;
          _error = problem;
        });
        return;
      }
      Navigator.pop(context, charm);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Could not finish the ornament. Try again.';
        });
      }
    }
  }

  _StudioPad get _painter =>
      _StudioPad(_mode, _glass, _strokes, _photo, _zoom, _offset);
  Offset get _photoLimit {
    final photo = _photo;
    if (photo == null) return Offset.zero;
    final scale = portraitSize * _zoom / math.min(photo.width, photo.height);
    return Offset(
      (photo.width * scale - portraitSize).abs() / 2,
      (photo.height * scale - portraitSize).abs() / 2,
    );
  }

  Offset _clamp(Offset p) {
    final limit = _photoLimit;
    return Offset(
      p.dx.clamp(-limit.dx, limit.dx),
      p.dy.clamp(-limit.dy, limit.dy),
    );
  }

  double _axis(bool horizontal) {
    final range = horizontal ? _photoLimit.dx : _photoLimit.dy;
    final value = horizontal ? _offset.dx : _offset.dy;
    return range <= 0 ? 0 : (value / range).clamp(-1.0, 1.0);
  }

  void _reframe(bool horizontal, double amount) {
    final limit = _photoLimit;
    setState(
      () => _offset = Offset(
        horizontal ? limit.dx * amount : _offset.dx,
        horizontal ? _offset.dy : limit.dy * amount,
      ),
    );
  }

  // ----------------------------------------------------------------- Bench

  Widget _pad(double side) {
    final ratio = portraitSize / side;
    void down(PointerDownEvent e) {
      if (_pointer != null || _busy) return;
      _pointer = e.pointer;
      _lastPoint = e.localPosition;
      if (_mode == Craft.draw) {
        setState(() {
          _removed.clear();
          _strokes.add(
            _Mark(Color(_ink), _width, _fold, e.localPosition * ratio),
          );
        });
      }
    }

    void move(PointerMoveEvent e) {
      if (e.pointer != _pointer) return;
      if (_mode == Craft.photo) {
        final delta = e.localPosition - _lastPoint;
        _lastPoint = e.localPosition;
        setState(() => _offset = _clamp(_offset + delta * ratio));
      } else if (_mode == Craft.draw && _strokes.isNotEmpty) {
        final next = e.localPosition * ratio;
        final points = _strokes.last.points;
        if ((next - points.last).distance > 1) {
          setState(() => points.add(next));
        }
      }
    }

    void up(int pointer) {
      if (pointer == _pointer) _pointer = null;
    }

    // Raw pointers keep strokes tracking the finger in every direction.
    return Semantics(
      label: _mode == Craft.photo
          ? 'Drag to position the picture'
          : 'Draw inside the circle',
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const SweepGradient(
            colors: [
              Color(0xff9d5627),
              gold,
              ivory,
              gold,
              Color(0xffb97337),
              gold,
              Color(0xff9d5627),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: fade(night, .6),
              blurRadius: 26,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipOval(
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: down,
            onPointerMove: move,
            onPointerUp: (e) => up(e.pointer),
            onPointerCancel: (e) => up(e.pointer),
            child: CustomPaint(
              key: const Key('drawing-pad'),
              size: Size.square(side),
              painter: _painter,
            ),
          ),
        ),
      ),
    );
  }

  Widget _bench(BoxConstraints box) {
    final size = box.biggest;
    final side = math.max(
      70.0,
      math.min(size.width - 60, size.height - 92).clamp(70.0, 300.0),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(painter: _BenchArt(Color(_glass))),
        if (_mode == Craft.paint)
          Semantics(
            label:
                'Preview of ${_shapeName(_kind)} ornament. Drag to swing it.',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _nudge(_swing.value > 0 ? -3.4 : 3.4),
              onPanUpdate: (d) {
                if (still(context)) return;
                _swing.value = (_swing.value - d.delta.dx * .006).clamp(
                  -.7,
                  .7,
                );
              },
              onPanEnd: (_) => _nudge(0),
              child: CustomPaint(painter: _HangingArt(_painted, _swing)),
            ),
          )
        else if (_mode == Craft.photo && _photo == null)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Press(
                name: 'Choose a photo',
                radius: pill,
                onTap: _busy ? null : _pick,
                child: Container(
                  width: side,
                  height: side,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: fade(night, .42),
                    border: Border.all(color: gold, width: 3),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.add_photo_alternate_outlined,
                        color: chalk,
                        size: 34,
                      ),
                      if (side > 130) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Choose a photo',
                          textAlign: TextAlign.center,
                          style: label.copyWith(color: chalk),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          )
        else
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 40),
              child: _pad(side - 16),
            ),
          ),
        Positioned(
          top: 8,
          left: 8,
          child: Floating(
            child: IconButton(
              tooltip: 'Close maker',
              onPressed: _busy ? null : () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded),
            ),
          ),
        ),
        Positioned(
          top: 8,
          right: 8,
          child: switch (_mode) {
            Craft.paint => Floating(
              child: IconButton(
                tooltip: 'Roll a design',
                onPressed: _roll,
                icon: const GlyphIcon(Glyph.dice, color: chalk),
              ),
            ),
            Craft.draw => Floating(
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Undo stroke',
                    icon: const Icon(Icons.undo_rounded),
                    onPressed: _strokes.isEmpty
                        ? null
                        : () => setState(
                            () => _removed.add(_strokes.removeLast()),
                          ),
                  ),
                  IconButton(
                    tooltip: 'Redo stroke',
                    icon: const Icon(Icons.redo_rounded),
                    onPressed: _removed.isEmpty
                        ? null
                        : () => setState(
                            () => _strokes.add(_removed.removeLast()),
                          ),
                  ),
                ],
              ),
            ),
            Craft.photo => const SizedBox.shrink(),
          },
        ),
      ],
    );
  }

  // ----------------------------------------------------------------- Tools

  Widget _strip(List<Widget> children, {int start = 0}) => SizedBox(
    height: 86 + 17 * MediaQuery.textScalerOf(context).scale(12.5) / 12.5,
    child: Strip(start: start, width: 74, children: children),
  );
  Widget _title(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
    child: Text(text, style: display(18)),
  );
  Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: child,
  );

  List<Widget> _paintTools() => [
    _title('Shape'),
    _strip(start: _shapes.indexOf(_kind), [
      for (final k in _shapes)
        Option(
          _shapeName(k),
          height: 72,
          selected: _kind == k,
          art: CharmArt(
            Charm(
              k,
              .5,
              .5,
              _glass,
              accent: _accent,
              pattern: k.blown ? _pattern : Pattern.plain,
            ),
          ),
          onTap: () => _change(() => _kind = k),
        ),
    ]),
    if (_kind.blown) ...[
      _title('Pattern'),
      _strip(start: _pattern.index, [
        for (final p in Pattern.values)
          Option(
            p.label,
            height: 72,
            selected: _pattern == p,
            art: CharmArt(
              Charm(_kind, .5, .5, _glass, accent: _accent, pattern: p),
            ),
            onTap: () => _change(() => _pattern = p),
          ),
      ]),
    ],
    _title('Glass'),
    _inset(
      Paints(swatches, _glass, (v) => _change(() => _glass = v), strip: true),
    ),
    if (_kind.blown) ...[
      _title('Paint'),
      _inset(
        Paints(
          const [
            cream,
            0xffffd378,
            0xffb8323f,
            0xff163b35,
            0xff51dfec,
            0xffff8db9,
            0xff172344,
          ],
          _accent,
          (v) => _change(() => _accent = v),
          strip: true,
        ),
      ),
    ],
    _title('Initials'),
    _inset(
      TextField(
        controller: _name,
        maxLength: 7,
        inputFormatters: [
          FilteringTextInputFormatter.deny(RegExp(r'[\x00-\x1f]')),
        ],
        decoration: const InputDecoration(
          labelText: 'Initials, a year or a tiny wish',
          hintText: 'Joy',
        ),
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _hang(),
      ),
    ),
  ];

  List<Widget> _drawTools() => [
    _title('Drag to draw on the glass'),
    _inset(
      ChipGrid(
        minWidth: 86,
        children: [
          for (final f in _Fold.values)
            Option(
              f.label,
              selected: _fold == f,
              onTap: () => setState(() => _fold = f),
            ),
        ],
      ),
    ),
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Text(switch (_fold) {
        _Fold.free => 'One line, exactly where you put it.',
        _Fold.mirror => 'Every line gets a twin on the other side.',
        _Fold.flake => 'Every line repeats six ways, like folded paper.',
      }, style: caption),
    ),
    _title('Ink'),
    _inset(
      Paints(swatches, _ink, (v) => setState(() => _ink = v), strip: true),
    ),
    _inset(
      Tune(
        'Brush',
        _width,
        (n) => setState(() => _width = n),
        low: 2,
        high: 29,
        unit: '${_width.round()} px',
      ),
    ),
    _title('Glass'),
    _inset(
      Paints(swatches, _glass, (v) => setState(() => _glass = v), strip: true),
    ),
  ];

  List<Widget> _photoTools() => [
    _title(_photo == null ? 'A photo in gold' : 'Drag to frame your photo'),
    if (_photo != null) ...[
      _inset(
        Tune(
          'Zoom',
          _zoom,
          (n) => setState(() {
            _zoom = n;
            _offset = _clamp(_offset);
          }),
          low: 1,
          high: 3,
          unit: '${_zoom.toStringAsFixed(1)}×',
        ),
      ),
      _inset(
        Tune(
          'Across',
          _axis(true),
          (n) => _reframe(true, n),
          key: const Key('photo-across'),
          low: -1,
          high: 1,
          unit: '${(_axis(true) * 100).round()}%',
        ),
      ),
      _inset(
        Tune(
          'Vertical',
          _axis(false),
          (n) => _reframe(false, n),
          key: const Key('photo-down'),
          low: -1,
          high: 1,
          unit: '${(_axis(false) * 100).round()}%',
        ),
      ),
    ],
    _inset(
      OutlinedButton.icon(
        onPressed: _pick,
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: Text(_photo == null ? 'Choose a photo' : 'Change photo'),
      ),
    ),
    const Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Text(
        'Only the small round crop is kept, inside your design. Nothing uploads.',
        style: caption,
      ),
    ),
  ];

  Widget _tools() => Material(
    color: paper,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: IgnorePointer(
            ignoring: _busy,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 14, bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _inset(
                    SegmentedButton<Craft>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(
                        selectedBackgroundColor: pine,
                        selectedForegroundColor: chalk,
                        side: const BorderSide(color: crease, width: 1.4),
                      ),
                      segments: [
                        for (final m in Craft.values)
                          ButtonSegment(value: m, label: Text(m.label)),
                      ],
                      selected: {_mode},
                      onSelectionChanged: (next) {
                        FocusScope.of(context).unfocus();
                        setState(() {
                          _mode = next.single;
                          _error = null;
                        });
                      },
                    ),
                  ),
                  ...switch (_mode) {
                    Craft.paint => _paintTools(),
                    Craft.draw => _drawTools(),
                    Craft.photo => _photoTools(),
                  },
                ],
              ),
            ),
          ),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    _error!,
                    style: caption.copyWith(
                      color: berry,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              FilledButton.icon(
                onPressed: _busy || !_ready ? null : _hang,
                icon: _busy
                    ? const SizedBox.square(
                        dimension: 17,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 18),
                label: Text(
                  widget.previous == null ? 'Hang on tree' : 'Update ornament',
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final wide = screen.width >= 700;
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        clipBehavior: Clip.antiAlias,
        insetPadding: wide ? const EdgeInsets.all(20) : EdgeInsets.zero,
        shape: wide ? null : const RoundedRectangleBorder(),
        child: ConstrainedBox(
          constraints: wide
              ? const BoxConstraints(maxWidth: 940, maxHeight: 700)
              : const BoxConstraints.expand(),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: LayoutBuilder(builder: (_, box) => _bench(box)),
                    ),
                    SizedBox(
                      width: math.min(420, screen.width * .5),
                      child: _tools(),
                    ),
                  ],
                )
              : SafeArea(
                  child: LayoutBuilder(
                    builder: (context, all) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: (all.maxHeight * .43).clamp(0, 380),
                          child: LayoutBuilder(
                            builder: (_, box) => _bench(box),
                          ),
                        ),
                        Expanded(child: _tools()),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

// A dark corner of the tree: one bough above, one warm light behind.
class _BenchArt extends CustomPainter {
  const _BenchArt(this.tint);
  final Color tint;
  @override
  void paint(Canvas c, Size size) {
    c.clipRect(Offset.zero & size);
    c.drawRect(
      Offset.zero & size,
      linear(Offset.zero, Offset(0, size.height), const [
        Color(0xff0b1c1f),
        Color(0xff1c3d3b),
        Color(0xff0d2022),
      ]),
    );
    glow(
      c,
      size.center(Offset(0, size.height * .06)),
      size.longestSide * .55,
      blend(tint, gold, .5),
      .34,
    );
    final r = math.Random(4);
    for (int i = 0; i < 17; i++) {
      final p = Offset(
        r.nextDouble() * size.width,
        r.nextDouble() * size.height,
      );
      final s = 6 + r.nextDouble() * 20;
      c.drawCircle(p, s, fill(fade(gold, .05)));
      glow(c, p, s * 1.6, gold, .1);
    }
    for (final (x, y) in [
      for (double x = -20; x < size.width + 40; x += 11)
        (x, 4 + 13 * math.sin(x / size.width * math.pi)),
    ]) {
      for (int i = 0; i < 3; i++) {
        final a = .5 + r.nextDouble() * 2.1;
        c.drawLine(
          Offset(x, y),
          Offset(x, y) + Offset.fromDirection(a, 25 + r.nextDouble() * 19),
          pen(
            blend(
              const Color(0xff1e6757),
              i == 0 ? ivory : ink,
              r.nextDouble() * .34,
            ),
            4,
          ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BenchArt old) => old.tint != tint;
}

class _HangingArt extends CustomPainter {
  _HangingArt(this.charm, this.swing) : super(repaint: swing);
  final Charm charm;
  final Animation<double> swing;
  @override
  void paint(Canvas c, Size size) {
    final r = math.min(size.width * .32, (size.height - 80) * .43);
    if (r <= 8) return;
    final hook = Offset(size.width / 2, 22);
    final drop = size.height * .53 - 22 + r * .1;
    c.translate(hook.dx, hook.dy);
    c.rotate(swing.value);
    c.drawLine(Offset.zero, Offset(0, drop - r * 1.2), pen(gold, 1.8));
    c.translate(0, drop);
    glow(c, Offset(r * .06, r * .24), r * 1.35, const Color(0xff010818), .6);
    drawCharm(c, charm, r);
  }

  @override
  bool shouldRepaint(_HangingArt old) => old.charm != charm;
}

class _StudioPad extends CustomPainter {
  const _StudioPad(
    this.mode,
    this.rim,
    this.strokes,
    this.photo,
    this.zoom,
    this.offset,
  );
  final Craft mode;
  final int rim;
  final List<_Mark> strokes;
  final ui.Image? photo;
  final double zoom;
  final Offset offset;
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / portraitSize);
    final bounds = Rect.fromLTWH(
      0,
      0,
      portraitSize.toDouble(),
      portraitSize.toDouble(),
    );
    c.clipPath(Path()..addOval(bounds));
    if (mode == Craft.photo && photo != null) {
      final image = photo!;
      final w = image.width.toDouble(), h = image.height.toDouble();
      final scale = portraitSize * zoom / math.min(w, h);
      c.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, w, h),
        Rect.fromCenter(
          center: bounds.center + offset,
          width: w * scale,
          height: h * scale,
        ),
        Paint()..filterQuality = FilterQuality.medium,
      );
    } else {
      c.drawRect(
        bounds,
        radial(bounds.center - const Offset(40, 50), 183, [
          blend(Color(rim), ink, .2),
          blend(Color(rim), ink, .72),
        ]),
      );
      for (final stroke in strokes) {
        for (int arm = 0; arm < stroke.fold.arms; arm++) {
          c.save();
          c.translate(bounds.center.dx, bounds.center.dy);
          if (stroke.fold == _Fold.mirror) {
            c.scale(arm == 0 ? 1 : -1, 1);
          } else {
            c.rotate(arm * math.pi * 2 / stroke.fold.arms);
          }
          c.translate(-bounds.center.dx, -bounds.center.dy);
          _stroke(c, stroke);
          if (stroke.fold == _Fold.flake) {
            c.translate(portraitSize.toDouble(), 0);
            c.scale(-1, 1);
            _stroke(c, stroke);
          }
          c.restore();
        }
      }
    }
    c.restore();
  }

  void _stroke(Canvas c, _Mark stroke) {
    final points = stroke.points;
    if (points.length == 1) {
      c.drawCircle(points.first, stroke.width * .5, fill(stroke.color));
      return;
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      final p = points[i - 1], mid = (points[i] + p) * .5;
      path.quadraticBezierTo(p.dx, p.dy, mid.dx, mid.dy);
    }
    path.lineTo(points.last.dx, points.last.dy);
    c.drawPath(path, pen(stroke.color, stroke.width));
  }

  @override
  bool shouldRepaint(_StudioPad old) => true;
}

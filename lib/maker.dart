import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ornaments.dart';
import 'pictures.dart';
import 'scene.dart';
import 'style.dart';

class Maker extends StatefulWidget {
  const Maker({super.key, this.previous, this.validate});
  final Charm? previous;
  // Runs before Navigator.pop so a full tree never discards freshly drawn art.
  final String? Function(Charm)? validate;
  @override
  State<Maker> createState() => _MakerState();
}

enum _Mode { monogram, draw, photo }

class _Mark {
  _Mark(this.color, this.width, Offset first) : points = [first];
  final Color color;
  final double width;
  final List<Offset> points;
}

class _MakerState extends State<Maker> {
  late final _name = TextEditingController(text: widget.previous?.text ?? '');
  late int _rim = widget.previous?.color ?? 0xffbc3148;
  int _ink = 0xfffff2d4;
  double _width = 8, _zoom = 1;
  Offset _offset = Offset.zero;
  final _strokes = <_Mark>[];
  final _removed = <_Mark>[];
  ui.Image? _photo;
  _Mode _mode = _Mode.monogram;
  bool _busy = false, _touching = false;
  int? _pointer;
  Offset _lastPoint = Offset.zero;
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    _photo?.dispose();
    super.dispose();
  }

  bool get _canHang => switch (_mode) {
    _Mode.monogram =>
      isValidText(_name.text.trim(), 24) && _name.text.trim().isNotEmpty,
    _Mode.draw => _strokes.isNotEmpty,
    _Mode.photo => _photo != null,
  };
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
    if (!_canHang || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final base =
        (widget.previous ??
                const Charm(Kind.locket, .5, .5, 0xffffffff, scale: 1.46))
            .copy(
              color: _rim,
              text: _mode == _Mode.monogram ? _name.text.trim() : '',
              image: widget.previous?.image ?? '',
            );
    // New art needs another picture slot. Check before the expensive canvas encode.
    if (_mode != _Mode.monogram && widget.previous == null) {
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
      if (_mode != _Mode.monogram) {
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
          _error = 'Could not finish the locket. Try again.';
        });
      }
    }
  }

  _StudioPad get _painter =>
      _StudioPad(_mode, _rim, _strokes, _photo, _zoom, _offset);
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

  Widget _pad(double side) {
    final ratio = portraitSize / side;
    void down(PointerDownEvent e) {
      if (_pointer != null) return;
      _pointer = e.pointer;
      _lastPoint = e.localPosition;
      if (_mode == _Mode.photo) {
        setState(() => _touching = true);
      } else if (_mode == _Mode.draw) {
        setState(() {
          _touching = true;
          _removed.clear();
          _strokes.add(_Mark(Color(_ink), _width, e.localPosition * ratio));
        });
      }
    }

    void move(PointerMoveEvent e) {
      if (e.pointer != _pointer) return;
      if (_mode == _Mode.photo) {
        final delta = e.localPosition - _lastPoint;
        _lastPoint = e.localPosition;
        setState(() => _offset = _clamp(_offset + delta * ratio));
      } else if (_mode == _Mode.draw && _strokes.isNotEmpty) {
        final next = e.localPosition * ratio;
        final points = _strokes.last.points;
        if ((next - points.last).distance > 1) {
          setState(() => points.add(next));
        }
      }
    }

    void up(int pointer) {
      if (pointer != _pointer) return;
      _pointer = null;
      if (_touching) setState(() => _touching = false);
    }

    // Raw pointers keep strokes tracking the finger even when it moves vertically
    // near a scroll boundary. Scrolling pauses for the duration of the gesture.
    return Semantics(
      label: _mode == _Mode.photo
          ? 'Drag to position the picture'
          : 'Draw inside the circle',
      child: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: Color(_rim),
          shape: BoxShape.circle,
          border: Border.all(width: 2, color: gold),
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

  @override
  Widget build(BuildContext context) {
    final side = math.min(
      238.0,
      math.min(
        MediaQuery.sizeOf(context).height * .305,
        MediaQuery.sizeOf(context).width - 94,
      ),
    );
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        insetPadding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 442),
          child: SingleChildScrollView(
            physics: _touching ? const NeverScrollableScrollPhysics() : null,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Make a keepsake', style: display(25)),
                    ),
                    IconButton(
                      tooltip: 'Close maker',
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                IgnorePointer(
                  ignoring: _busy,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<_Mode>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: _Mode.monogram,
                            label: Text('Text'),
                          ),
                          ButtonSegment(value: _Mode.draw, label: Text('Draw')),
                          ButtonSegment(
                            value: _Mode.photo,
                            label: Text('Photo'),
                          ),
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
                      const SizedBox(height: 15),
                      if (_mode == _Mode.monogram) ...[
                        Center(
                          child: CustomPaint(
                            size: Size.square(math.min(172.0, side)),
                            painter: CharmIcon(
                              Charm(
                                Kind.locket,
                                .5,
                                .5,
                                _rim,
                                text: _name.text.trim().isEmpty
                                    ? 'Joy'
                                    : _name.text.trim(),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _name,
                          maxLength: 7,
                          inputFormatters: [
                            FilteringTextInputFormatter.deny(
                              RegExp(r'[\x00-\x1f]'),
                            ),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Initials, a date or a tiny wish',
                            hintText: 'Joy',
                          ),
                          textCapitalization: TextCapitalization.sentences,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => _hang(),
                        ),
                      ] else if (_mode == _Mode.draw) ...[
                        Center(child: _pad(side)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Drag to draw on the glass',
                                style: caption,
                              ),
                            ),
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
                        Paints(
                          swatches.take(7).toList(),
                          _ink,
                          (v) => setState(() => _ink = v),
                        ),
                        Tune(
                          'Brush',
                          _width,
                          (n) => setState(() => _width = n),
                          low: 2,
                          high: 29,
                          unit: '${_width.round()} px',
                        ),
                      ] else ...[
                        if (_photo != null) ...[
                          Center(child: _pad(side)),
                          const Text(
                            'Drag to frame your photo',
                            style: caption,
                            textAlign: TextAlign.center,
                          ),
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
                          Tune(
                            'Across',
                            _axis(true),
                            (n) => _reframe(true, n),
                            key: const Key('photo-across'),
                            low: -1,
                            high: 1,
                            unit: '${(_axis(true) * 100).round()}%',
                          ),
                          Tune(
                            'Vertical',
                            _axis(false),
                            (n) => _reframe(false, n),
                            key: const Key('photo-down'),
                            low: -1,
                            high: 1,
                            unit: '${(_axis(false) * 100).round()}%',
                          ),
                        ],
                        OutlinedButton.icon(
                          onPressed: _pick,
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          label: Text(
                            _photo == null ? 'Choose a photo' : 'Change photo',
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Only the small crop is stored in your scene. No upload.',
                          style: caption,
                        ),
                      ],
                      const Section('Glass colour', top: 10),
                      Paints(
                        swatches.take(7).toList(),
                        _rim,
                        (v) => setState(() => _rim = v),
                      ),
                    ],
                  ),
                ),
                if (_error != null)
                  Text(_error!, style: caption.copyWith(color: rose)),
                const SizedBox(height: 15),
                FilledButton.icon(
                  onPressed: _busy || !_canHang ? null : _hang,
                  icon: _busy
                      ? const SizedBox.square(
                          dimension: 17,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: Text(
                    widget.previous == null
                        ? 'Hang on tree'
                        : 'Update keepsake',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
  final _Mode mode;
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
    if (mode == _Mode.photo && photo != null) {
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
          blend(Color(rim), ink, .33),
          blend(Color(rim), ink, .79),
        ]),
      );
      for (final stroke in strokes) {
        final points = stroke.points;
        if (points.length == 1) {
          c.drawCircle(points.first, stroke.width * .5, fill(stroke.color));
          continue;
        }
        final path = Path()..moveTo(points.first.dx, points.first.dy);
        for (int i = 1; i < points.length; i++) {
          final p = points[i - 1], mid = (points[i] + p) * .5;
          path.quadraticBezierTo(p.dx, p.dy, mid.dx, mid.dy);
        }
        path.lineTo(points.last.dx, points.last.dy);
        c.drawPath(path, pen(stroke.color, stroke.width));
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_StudioPad old) => true;
}
